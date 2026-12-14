module ssfm_audio (
    input  wire clk,
    input  wire reset,
    input  wire fm_write,      // one clock for each CPU write to $FF56/$FF57
    input  wire psg_write,     // one clock for each CPU write to $FF5C/$FF5D
    input  wire port_data,     // address bit 0: 0 = register address, 1 = data
    input  wire [7:0] cpu_data,
    input  wire [5:0] joy_a,
    input  wire [5:0] joy_b,
    output wire [7:0] psg_data,
    output wire signed [15:0] fm_sample,
    output wire [9:0] psg_sample
);

// The Dragon's 57.272727 MHz system clock gives the OPLL's 3.579545 MHz
// clock enable. The YM2149's SEL pin divides that clock by two.
reg [3:0] divider;
wire ce_opll = divider == 4'd0;
always @(posedge clk)
    divider <= reset ? 4'd0 : divider + 4'd1;

// The YM2413 needs 12 cycles after an address write and 84 cycles after
// a data write. The CPU cannot wait, so FM writes go into a FIFO that
// feeds the chip at that rate. A full FIFO drops the write.
reg [8:0] fm_fifo [0:15];
reg [3:0] fm_head, fm_tail;
wire fm_empty = fm_head == fm_tail;
wire fm_full = fm_tail + 4'd1 == fm_head;
wire [8:0] fm_next = fm_fifo[fm_head];

reg [6:0] fm_busy;
reg [1:0] fm_strobe;
reg fm_a0;
reg [7:0] fm_data;

// Hold each write across two chip enables, then allow time for the
// chip to finish before the next address or data byte.
always @(posedge clk) begin
    if (reset) begin
        fm_head <= 0;
        fm_tail <= 0;
        fm_busy <= 0;
        fm_strobe <= 0;
    end else begin
        if (fm_write && !fm_full) begin
            fm_fifo[fm_tail] <= {port_data, cpu_data};
            fm_tail <= fm_tail + 4'd1;
        end
        if (ce_opll) begin
            if (fm_busy != 0) fm_busy <= fm_busy - 1'd1;
            if (fm_strobe != 0) fm_strobe <= fm_strobe - 1'd1;
        end
        if (!fm_empty && fm_busy == 0 && fm_strobe == 0) begin
            fm_head <= fm_head + 4'd1;
            fm_a0 <= fm_next[8];
            fm_data <= fm_next[7:0];
            fm_strobe <= 2;
            fm_busy <= fm_next[8] ? 7'd86 : 7'd14;
        end
    end
end

IKAOPLL #(
    .FULLY_SYNCHRONOUS(1), .FAST_RESET(1),
    .ALTPATCH_CONFIG_MODE(0), .USE_PIPELINED_MULTIPLIER(1)
) opll (
    .i_XIN_EMUCLK(clk), .i_phiM_PCEN_n(!ce_opll), .i_IC_n(!reset),
    .i_ALTPATCH_EN(1'b0), .i_CS_n(fm_strobe == 0), .i_WR_n(fm_strobe == 0),
    .i_A0(fm_a0), .i_D(fm_data),
    .i_ACC_SIGNED_MOVOL(5'sd9), .i_ACC_SIGNED_ROVOL(5'sd15),
    .o_ACC_SIGNED(fm_sample)
);

reg [3:0] psg_address;
reg psg_selected;
always @(posedge clk) begin
    if (reset) begin
        psg_address <= 0;
        psg_selected <= 1;
    end else if (psg_write && !port_data) begin
        psg_address <= cpu_data[3:0];
        psg_selected <= cpu_data[7:4] == 0;
    end
end

wire [7:0] psg_read;
assign psg_data = psg_selected ? psg_read : 8'hff;
jt49 psg (
    .rst_n(!reset), .clk(clk), .clk_en(ce_opll), .sel(1'b0),
    .addr(psg_address), .cs_n(!psg_selected), .wr_n(!(psg_write && port_data)),
    .din(cpu_data), .dout(psg_read), .sound(psg_sample),
    .A(), .B(), .C(), .sample(),
    .IOA_in({2'b11, ~joy_a}), .IOB_in({2'b11, ~joy_b}), .IOA_out(), .IOB_out()
);

endmodule
