// iMMUnity memory management unit (Jim Brain) for the Dragon and CoCo 1/2.
//
// The board gives a CoCo 3 style MMU and up to 2 MiB of RAM:
//   $FF90  INIT0: bit 7 = 0 maps $FFE0-$FFFF (vectors) to board RAM,
//                 bit 6 = MMU on, bit 3 = pin $FExx to block $3F
//   $FF91  INIT1: bit 0 = task (selects one of the two DAT sets)
//   $FFA0-$FFA7  task 0 DAT, one block number for each 8 KiB page
//   $FFA8-$FFAF  task 1 DAT
// All registers read back. Reset sets INIT0 to $80 (MMU off).
//
// Blocks $38-$3F are the machine's own 64 KiB (RAM, ROM and I/O through
// the SAM). All other blocks are board RAM. The $FFxx page is always
// block $3F. In block $3F, the part under the I/O page is board RAM.
//
// The module sits between the CPU and the SAM. bus_addr and bus_rw_n go
// to the SAM and to the address decoders. When the board answers (a
// register or board RAM), the SAM sees a read of $FFFF and cpu_din must
// come from read_data. Board RAM is external: one ext_req pulse for each
// access, and ext_rdata must be valid before E falls.
//
// The behaviour follows XRoar (src/dragon/immunity.c).

module immunity (
    input  wire        clk,
    input  wire        reset_n,
    input  wire        enabled,

    input  wire [15:0] cpu_addr,
    input  wire        cpu_rw,
    input  wire [7:0]  cpu_dout,
    input  wire        clk_e,
    input  wire        write_strobe,   // one clk for each CPU write (SAM WR_CK_ENA)

    output wire [15:0] bus_addr,
    output wire        bus_rw,
    output wire        read_cs,        // drive cpu_din with read_data
    output wire [7:0]  read_data,

    output reg         ext_req,        // one clk: start a board RAM access
    output wire        ext_we,
    output wire [20:0] ext_addr,
    output wire [7:0]  ext_wdata,
    input  wire [7:0]  ext_rdata
);

reg [7:0] init0 = 8'h80;
reg [7:0] init1 = 8'h00;
reg [7:0] dat [0:15];

wire reg_init0 = cpu_addr == 16'hff90;
wire reg_init1 = cpu_addr == 16'hff91;
wire reg_dat   = cpu_addr[15:4] == 12'hffa;
wire reg_cs    = enabled && (reg_init0 || reg_init1 || reg_dat);

always @(posedge clk) begin
    if (!reset_n) init0 <= 8'h80;
    else if (reg_cs && !cpu_rw && write_strobe) begin
        if (reg_init0) init0 <= cpu_dout;
        if (reg_init1) init1 <= cpu_dout;
        if (reg_dat) dat[cpu_addr[3:0]] <= cpu_dout;
    end
end

wire [7:0] reg_value = reg_init0 ? init0 :
                       reg_init1 ? init1 : dat[cpu_addr[3:0]];

// Address translation
wire mmu_on = enabled && init0[6];
wire ffxx   = cpu_addr[15:8] == 8'hff;
wire altvec = cpu_addr[15:5] == 11'h7ff && !init0[7];
wire io     = ffxx && !altvec;
wire pinned = ffxx || (cpu_addr[15:8] == 8'hfe && init0[3]);
wire [7:0] block = pinned ? 8'h3f : dat[{init1[0], cpu_addr[15:13]}];
// Blocks $38-$3F become 0-7: the machine's own memory.
wire [7:0] bank = block ^ 8'h38;
wire machine_mem = bank[7:3] == 5'd0;
wire board_ram = !machine_mem ||
                 (bank[2:0] == 3'd7 && cpu_addr[12:8] == 5'h1f && !io);

wire ext_cs = mmu_on && !reg_cs && board_ram;
wire claim = reg_cs || ext_cs;

assign bus_addr = claim ? 16'hffff :
                  mmu_on ? {bank[2:0], cpu_addr[12:0]} : cpu_addr;
assign bus_rw = claim ? 1'b1 : cpu_rw;
assign read_cs = claim;
assign read_data = reg_cs ? reg_value : ext_rdata;

assign ext_addr = {bank, cpu_addr[12:0]};
assign ext_we = !cpu_rw;
assign ext_wdata = cpu_dout;

// The CPU sets its address and write data as E falls. Start the access
// two clocks later, so that a read is back before the next fall of E.
reg e_d;
reg [1:0] issue;
always @(posedge clk) begin
    e_d <= clk_e;
    issue <= {issue[0], e_d & ~clk_e};
    ext_req <= issue[1] && ext_cs;
end

endmodule
