// SuperSprite FM+ cartridge for the Dragon and CoCo.
//
// The cartridge sits in Multi-Pak slot 1. It answers cartridge I/O only
// when the Multi-Pak SCS selects slot 1:
//   $FF56-$FF57  YM2413 (OPLL) address and data, write only
//   $FF58-$FF5B  V9958 ports 0-3
//   $FF5C-$FF5D  YM2149 (PSG) address and data
//   $FF5E        video switch (bit 0: 1 = Dragon picture, 0 = V9958)
// The video switch is also at $FF7E, whatever slot SCS selects.
//
// Clocks: clk is the Dragon system clock (57.272727 MHz on MiSTer; the
// audio divides it by 16). clk_vdp is the V9958 clock, 21.477 MHz.
// The V9958 VRAM uses 128 KiB of block RAM.

module ssfm (
    input  wire        clk,
    input  wire        clk_vdp,
    input  wire        reset_n,
    input  wire        enabled,        // cartridge present (in the Multi-Pak)
    input  wire        vdp_locked,     // clk_vdp is stable (asynchronous)
    input  wire        slot_selected,  // Multi-Pak SCS selects slot 1

    // CPU bus
    input  wire [15:0] cpu_addr,
    input  wire        cpu_rw,
    input  wire [7:0]  cpu_dout,
    input  wire        clk_e,
    input  wire        write_strobe,   // one clk for each CPU write (SAM WR_CK_ENA)
    output wire        active,         // cartridge enabled and clk_vdp stable
    output wire        read_cs,        // drive cpu_din with read_data
    output reg  [7:0]  read_data,
    output wire        nmi,

    // Joystick inputs of the YM2149 ports A and B: {B2, B1, up, down, left, right}
    input  wire [5:0]  joy_a,
    input  wire [5:0]  joy_b,

    // Video
    input  wire [1:0]  video_source,   // 0 = software switch, 1 = Dragon, 2 = V9958
    output wire        display,        // show the V9958 picture
    output wire        pixel,          // V9958 pixel enable in the clk domain
    output wire [22:0] video,          // {R6, G6, B6, HS, VS, HBL, VBL, field}

    // Audio
    output wire signed [15:0] fm_sample,
    output wire [9:0]  psg_sample
);

(* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg [1:0] vdp_lock_sync;
always @(posedge clk)
    vdp_lock_sync <= {vdp_lock_sync[0], vdp_locked};

assign active = enabled && vdp_lock_sync[1];
wire reset = !reset_n || !active;

wire slot = active && slot_selected;
wire vdp_ports = slot && cpu_addr[15:2] == 14'h3fd6;   // $FF58-$FF5B
wire fm_ports  = slot && cpu_addr[15:1] == 15'h7fab;   // $FF56-$FF57
wire psg_ports = slot && cpu_addr[15:1] == 15'h7fae;   // $FF5C-$FF5D
wire mux_port  = active && (cpu_addr == 16'hff7e || (slot_selected && cpu_addr == 16'hff5e));

reg native_video;
always @(posedge clk) begin
    if (reset) native_video <= 1;
    else if (mux_port && !cpu_rw && write_strobe) native_video <= cpu_dout[0];
end
assign display = active && (video_source == 2'd2 || (video_source == 2'd0 && !native_video));

// The CPU sets its address and write data as E falls. Send the access
// two clocks later: a read then has most of the cycle to come back.
reg e_d;
reg [1:0] issue;
always @(posedge clk) begin
    e_d <= clk_e;
    issue <= {issue[0], e_d & ~clk_e};
end

wire vdp_nmi;
wire [7:0] vdp_data;

ssfm_vdp supersprite (
    .clk_cpu(clk),
    .clk_vdp(clk_vdp),
    .reset(reset),
    .cpu_access(vdp_ports && issue[1]),
    .cpu_write(!cpu_rw),
    .cpu_port(cpu_addr[1:0]),
    .cpu_data(cpu_dout),
    .cpu_response(vdp_data),
    .cpu_nmi(vdp_nmi),
    .video_ce(pixel),
    .video(video)
);

wire [7:0] psg_data;

ssfm_audio supersprite_audio (
    .clk(clk),
    .reset(reset),
    .fm_write(fm_ports && !cpu_rw && write_strobe),
    .psg_write(psg_ports && !cpu_rw && write_strobe),
    .port_data(cpu_addr[0]),
    .cpu_data(cpu_dout),
    .joy_a(joy_a),
    .joy_b(joy_b),
    .psg_data(psg_data),
    .fm_sample(fm_sample),
    .psg_sample(psg_sample)
);

assign nmi = active && vdp_nmi;

// The YM2413 and the PSG address port read as $FF.
assign read_cs = vdp_ports || fm_ports || psg_ports;
always_comb begin
    if (vdp_ports) read_data = vdp_data;
    else if (psg_ports && cpu_addr[0]) read_data = psg_data;
    else read_data = 8'hff;
end

endmodule
