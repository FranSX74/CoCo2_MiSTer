// Shares rtl/sdram.sv (8-bit mode) between two clients.
//
// Port A (board RAM of the iMMUnity) has priority. It gives a one-clock
// request and must have its read data before the CPU samples it.
// Port B (cassette) gives a level read request; its data stays in a
// register until its next request, so a port A access cannot change it.
//
// A download (ioctl) uses the SDRAM directly; the requests wait.

module sdram_arbiter (
    input  wire        clk,

    input  wire        a_req,        // one clk
    input  wire        a_we,
    input  wire [24:0] a_addr,
    input  wire [7:0]  a_wdata,
    output reg  [7:0]  a_rdata,

    input  wire        b_rd,         // cassette: a rising edge starts a read
    input  wire [24:0] b_addr,
    output reg  [7:0]  b_rdata,

    input  wire        dl_active,    // ioctl download in progress
    input  wire        dl_we,
    input  wire [24:0] dl_addr,
    input  wire [7:0]  dl_data,

    // to rtl/sdram.sv
    output wire [24:0] addr,
    output wire [7:0]  wdata,
    output wire        rd,
    output wire        we,
    input  wire [15:0] rdata,
    input  wire        ready
);

localparam IDLE = 2'd0, START = 2'd1, WAIT = 2'd2;

reg [1:0] state = IDLE;
reg a_pending = 0, b_pending = 0;
reg owner_a;
reg we_r, rd_r;
reg [24:0] addr_r;
reg [7:0] wdata_r;
reg b_rd_d;
reg [1:0] settle;

assign addr  = dl_active ? dl_addr : addr_r;
assign wdata = dl_active ? dl_data : wdata_r;
assign we    = dl_active ? dl_we : we_r;
assign rd    = dl_active ? 1'b0 : rd_r;

always @(posedge clk) begin
    b_rd_d <= b_rd;
    if (a_req) a_pending <= 1;
    if (b_rd && !b_rd_d) b_pending <= 1;

    case (state)
    IDLE: if (!dl_active && (a_pending || b_pending)) begin
        owner_a <= a_pending;
        if (a_pending) begin
            addr_r <= a_addr;
            wdata_r <= a_wdata;
            we_r <= a_we;
            rd_r <= !a_we;
            a_pending <= a_req;
        end else begin
            addr_r <= b_addr;
            rd_r <= 1;
            b_pending <= 0;
        end
        settle <= 2'd2;
        state <= START;
    end
    // The controller sees the edge and clears ready on the next clock.
    START: begin
        we_r <= 0;
        rd_r <= 0;
        settle <= settle - 2'd1;
        if (settle == 0) state <= WAIT;
    end
    WAIT: if (ready) begin
        if (owner_a) a_rdata <= rdata[7:0];
        else b_rdata <= rdata[7:0];
        state <= IDLE;
    end
    default: state <= IDLE;
    endcase
end

endmodule
