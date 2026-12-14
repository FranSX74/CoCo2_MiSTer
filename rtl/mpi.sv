// Dragon/CoCo Multi-Pak interface: the slot switch register at $FF7F.
//
// Bits 5-4 (CTS) select the slot that answers ROM reads at $C000-$FEFF.
// Bits 1-0 (SCS) select the slot that answers cartridge I/O at $FF40-$FF5F.
// Slot numbers are 0-3 for slots 1-4. After reset both select slot 4,
// where the disk controller is.
//
// When enabled is 0 the register does not answer and slot 4 stays selected.

module mpi (
    input  wire       clk,
    input  wire       reset_n,
    input  wire       enabled,
    input  wire [15:0] cpu_addr,
    input  wire       cpu_rw,
    input  wire [7:0] cpu_dout,
    input  wire       write_strobe,  // one clk for each CPU write (SAM WR_CK_ENA)

    output wire       reg_cs,        // the CPU addresses $FF7F
    output wire [7:0] reg_dout,      // read value of $FF7F
    output reg  [1:0] cts,
    output reg  [1:0] scs
);

localparam [1:0] DISK_SLOT = 2'd3;

assign reg_cs = enabled && cpu_addr == 16'hFF7F;
assign reg_dout = {2'b00, cts, 2'b00, scs};

always @(posedge clk) begin
    if (!reset_n) begin
        cts <= DISK_SLOT;
        scs <= DISK_SLOT;
    end else if (reg_cs && !cpu_rw && write_strobe) begin
        cts <= cpu_dout[5:4];
        scs <= cpu_dout[1:0];
    end
end

endmodule
