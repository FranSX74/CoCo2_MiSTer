// Glenside-style IDE interface with one ATA hard disk (LBA only).
//
// CPU registers (16 bytes from the base address, $FF50 on the Dragon):
//   +0..+7  ATA task file: data, error/features, sector count, LBA 0-7,
//           LBA 8-15, LBA 16-23, device/head (LBA 24-27), status/command
//   +8..+F  data latch: the high byte of the 16-bit data register.
//           Read +0 to get the low byte; it loads the high byte into the
//           latch. To write a word, write the latch first, then +0.
//
// The disk image is a raw file of 512-byte sectors, through a MiSTer-style
// block device port (one 512-byte block for each request). The drive
// reports LBA only, with no CHS geometry. Drive 1 is not present.
//
// The behaviour follows XRoar (src/ide.c).

module ide (
    input  wire        clk,
    input  wire        reset_n,

    // CPU bus
    input  wire        cs,            // the CPU addresses the 16 registers
    input  wire [3:0]  addr,
    input  wire        cpu_rw,
    input  wire [7:0]  cpu_dout,
    input  wire        strobe,        // one clk near the end of each CPU cycle
    output reg  [7:0]  read_data,     // valid from strobe to the end of the cycle

    // Block device
    input  wire        img_mounted,   // one clk when an image is mounted
    input  wire        img_readonly,
    input  wire [63:0] img_size,
    output reg  [31:0] sd_lba,
    output reg         sd_rd,
    output reg         sd_wr,
    input  wire        sd_ack,
    input  wire [8:0]  sd_buff_addr,
    input  wire [7:0]  sd_buff_dout,
    output reg  [7:0]  sd_buff_din,
    input  wire        sd_buff_wr
);

localparam ST_BSY = 8'h80, ST_DRDY = 8'h40, ST_DSC = 8'h10, ST_DRQ = 8'h08, ST_ERR = 8'h01;
localparam ERR_ABRT = 8'h04, ERR_IDNF = 8'h10;

localparam S_IDLE = 3'd0, S_RD_REQ = 3'd1, S_RD_BUSY = 3'd2, S_DATA_IN = 3'd3,
           S_DATA_OUT = 3'd4, S_WR_REQ = 3'd5, S_WR_BUSY = 3'd6;

reg        present = 0;
reg        readonly = 0;
reg [31:0] sectors = 0;

reg [7:0]  status, error, feature, count, lba1, lba2, lba3, lba4;
reg [7:0]  data_latch;
reg        eightbit;
reg        identify;
reg [2:0]  state;
reg [8:0]  ptr;           // byte in the sector buffer
reg [8:0]  remaining;     // sectors left in the command
reg [27:0] lba;

// Sector buffer: even bytes and odd bytes, so the CPU gets a word at once.
reg [7:0] buf_lo [0:255];
reg [7:0] buf_hi [0:255];
reg [7:0] lo_q, hi_q, hps_lo_q, hps_hi_q;
reg       hps_odd;

wire cpu_buf_we = cs && !cpu_rw && strobe && addr == 4'd0 && state == S_DATA_OUT;

always @(posedge clk) begin
    if (sd_buff_wr && sd_ack && !sd_buff_addr[0]) buf_lo[sd_buff_addr[8:1]] <= sd_buff_dout;
    hps_lo_q <= buf_lo[sd_buff_addr[8:1]];
end
always @(posedge clk) begin
    if (sd_buff_wr && sd_ack && sd_buff_addr[0]) buf_hi[sd_buff_addr[8:1]] <= sd_buff_dout;
    hps_hi_q <= buf_hi[sd_buff_addr[8:1]];
end
always @(posedge clk) hps_odd <= sd_buff_addr[0];
always @(*) sd_buff_din = hps_odd ? hps_hi_q : hps_lo_q;

// In eight-bit mode each byte goes to the half that ptr selects.
always @(posedge clk) begin
    if (cpu_buf_we && (!eightbit || !ptr[0])) buf_lo[ptr[8:1]] <= cpu_dout;
    lo_q <= buf_lo[ptr[8:1]];
end
always @(posedge clk) begin
    if (cpu_buf_we && (!eightbit || ptr[0])) buf_hi[ptr[8:1]] <= eightbit ? cpu_dout : data_latch;
    hi_q <= buf_hi[ptr[8:1]];
end

// IDENTIFY DEVICE data, word by word. ATA strings put the first
// character of each pair in the high byte.
function [15:0] ident_word(input [7:0] w, input [31:0] n);
    case (w)
        8'd0:  ident_word = 16'h8040;                 // non-removable
        8'd10: ident_word = "MI"; 8'd11: ident_word = "ST";
        8'd12: ident_word = "ER"; 8'd13: ident_word = "00";
        8'd14: ident_word = "00"; 8'd15: ident_word = "00";
        8'd16: ident_word = "00"; 8'd17: ident_word = "00";
        8'd18: ident_word = "00"; 8'd19: ident_word = "01";
        8'd23: ident_word = "A0"; 8'd24: ident_word = "01";
        8'd25: ident_word = ".0"; 8'd26: ident_word = "01";
        8'd27: ident_word = "MI"; 8'd28: ident_word = "ST";
        8'd29: ident_word = "ER"; 8'd30: ident_word = " I";
        8'd31: ident_word = "DE"; 8'd32: ident_word = " D";
        8'd33: ident_word = "IS"; 8'd34: ident_word = "K ";
        8'd49: ident_word = 16'h0200;                 // LBA
        8'd51: ident_word = 16'hF000;                 // PIO cycle time
        8'd57, 8'd60: ident_word = n[15:0];
        8'd58, 8'd61: ident_word = n[31:16];
        default: ident_word = (w >= 8'd35 && w <= 8'd46) ? "  " : 16'h0000;
    endcase
endfunction

wire [15:0] ident_value = ident_word(ptr[8:1], sectors);
wire [15:0] word_value = identify ? ident_value : {hi_q, lo_q};
wire [7:0]  data_low = eightbit ? (ptr[0] ? word_value[15:8] : word_value[7:0]) : word_value[7:0];

wire drive1 = lba4[4];
wire active = present && !drive1;

reg [7:0] reg_value;
always @(*) begin
    if (addr[3]) reg_value = data_latch;
    else if (!active) reg_value = addr[2:0] == 3'd6 ? lba4 : 8'h00;
    else case (addr[2:0])
        3'd0: reg_value = state == S_DATA_IN ? data_low : 8'hff;
        3'd1: reg_value = error;
        3'd2: reg_value = count;
        3'd3: reg_value = lba1;
        3'd4: reg_value = lba2;
        3'd5: reg_value = lba3;
        3'd6: reg_value = lba4;
        default: reg_value = status;
    endcase
end

wire [27:0] cmd_lba = {lba4[3:0], lba3, lba2, lba1};
wire        lba_mode = lba4[6];
wire        lba_ok = lba_mode && {4'd0, cmd_lba} < sectors;
wire [8:0]  cmd_count = count == 8'd0 ? 9'd256 : {1'b0, count};

// End of one data sector
wire [8:0] step = eightbit ? 9'd1 : 9'd2;
wire last_byte = ptr + step == 9'd0;  // ptr wraps after byte 511

always @(posedge clk) begin
    if (img_mounted) begin
        present <= img_size != 0;
        readonly <= img_readonly;
        sectors <= img_size[40:9];
    end

    if (!reset_n) begin
        state <= S_IDLE;
        status <= ST_DRDY;
        error <= 8'h01;
        count <= 8'h01;
        lba1 <= 8'h01;
        lba2 <= 8'h00;
        lba3 <= 8'h00;
        lba4 <= 8'h00;
        eightbit <= 0;
        identify <= 0;
        sd_rd <= 0;
        sd_wr <= 0;
    end else begin
        // CPU access
        if (cs && strobe) begin
            if (cpu_rw) begin
                read_data <= reg_value;
                if (!addr[3] && addr[2:0] == 3'd0 && active && state == S_DATA_IN) begin
                    if (!eightbit) data_latch <= word_value[15:8];
                    ptr <= ptr + step;
                    if (last_byte) begin
                        identify <= 0;
                        if (remaining == 9'd1) begin
                            state <= S_IDLE;
                            status <= (status & ~(ST_BSY | ST_DRQ)) | ST_DRDY;
                        end else begin
                            lba <= lba + 28'd1;
                            remaining <= remaining - 9'd1;
                            state <= S_RD_REQ;
                            status <= (status & ~ST_DRQ) | ST_BSY;
                        end
                    end
                end
            end else if (addr[3]) begin
                data_latch <= cpu_dout;
            end else if (addr[2:0] == 3'd6 && !(active && (status & ST_BSY))) begin
                lba4 <= cpu_dout & 8'h5f;           // LBA, DEV and head bits
            end else if (active && !(status & ST_BSY)) begin
                case (addr[2:0])
                3'd0: if (state == S_DATA_OUT) begin
                    ptr <= ptr + step;
                    if (last_byte) begin
                        state <= S_WR_REQ;
                        status <= (status & ~ST_DRQ) | ST_BSY;
                    end
                end
                3'd1: feature <= cpu_dout;
                3'd2: count <= cpu_dout;
                3'd3: lba1 <= cpu_dout;
                3'd4: lba2 <= cpu_dout;
                3'd5: lba3 <= cpu_dout;
                3'd7: begin
                    // Issue a command. Most commands complete at once.
                    error <= 8'h00;
                    state <= S_IDLE;
                    identify <= 0;
                    ptr <= 9'd0;
                    case (cpu_dout)
                    8'hEC: begin                                  // IDENTIFY DEVICE
                        identify <= 1;
                        remaining <= 9'd1;
                        state <= S_DATA_IN;
                        status <= ST_DRDY | ST_DSC | ST_DRQ;
                    end
                    8'h20, 8'h21: begin                           // READ SECTORS
                        if (lba_ok) begin
                            lba <= cmd_lba;
                            remaining <= cmd_count;
                            state <= S_RD_REQ;
                            status <= ST_BSY;
                        end else begin
                            error <= ERR_IDNF;
                            status <= ST_DRDY | ST_ERR;
                        end
                    end
                    8'h30, 8'h31: begin                           // WRITE SECTORS
                        if (lba_ok && !readonly) begin
                            lba <= cmd_lba;
                            remaining <= cmd_count;
                            state <= S_DATA_OUT;
                            status <= ST_DSC | ST_DRQ;
                        end else begin
                            error <= readonly ? ERR_ABRT : ERR_IDNF;
                            status <= ST_DRDY | ST_ERR;
                        end
                    end
                    8'h40, 8'h41, 8'h70, 8'h71, 8'h72, 8'h73,     // VERIFY, SEEK
                    8'h74, 8'h75, 8'h76, 8'h77, 8'h78, 8'h79,
                    8'h7A, 8'h7B, 8'h7C, 8'h7D, 8'h7E, 8'h7F: begin
                        if (lba_ok) status <= ST_DRDY | ST_DSC;
                        else begin
                            error <= ERR_IDNF;
                            status <= ST_DRDY | ST_ERR;
                        end
                    end
                    8'h90: begin                                  // EXECUTE DIAGNOSTICS
                        error <= 8'h01;
                        count <= 8'h01;
                        lba1 <= 8'h01;
                        lba2 <= 8'h00;
                        lba3 <= 8'h00;
                        lba4 <= 8'h00;
                        status <= ST_DRDY;
                    end
                    8'h91: status <= ST_DRDY | ST_DSC;            // INITIALIZE PARAMETERS
                    8'hEF: begin                                  // SET FEATURES
                        status <= ST_DRDY | ST_DSC;
                        case (feature)
                        8'h01: eightbit <= 1;
                        8'h81: eightbit <= 0;
                        8'h03: if (count[7:4] >= 4'h2) begin
                            error <= ERR_ABRT;
                            status <= ST_DRDY | ST_ERR;
                        end
                        default: begin
                            error <= ERR_ABRT;
                            status <= ST_DRDY | ST_ERR;
                        end
                        endcase
                    end
                    default: begin
                        if (cpu_dout[7:4] == 4'h1) status <= ST_DRDY | ST_DSC;   // RECALIBRATE
                        else begin
                            error <= ERR_ABRT;
                            status <= ST_DRDY | ST_ERR;
                        end
                    end
                    endcase
                end
                default: ;
                endcase
            end
        end

        // Block device transfers
        case (state)
        S_RD_REQ: begin
            sd_lba <= {4'd0, lba};
            sd_rd <= 1;
            if (sd_ack) begin
                sd_rd <= 0;
                state <= S_RD_BUSY;
            end
        end
        S_RD_BUSY: if (!sd_ack) begin
            ptr <= 9'd0;
            state <= S_DATA_IN;
            status <= ST_DRDY | ST_DSC | ST_DRQ;
        end
        S_WR_REQ: begin
            sd_lba <= {4'd0, lba};
            sd_wr <= 1;
            if (sd_ack) begin
                sd_wr <= 0;
                state <= S_WR_BUSY;
            end
        end
        S_WR_BUSY: if (!sd_ack) begin
            ptr <= 9'd0;
            if (remaining == 9'd1) begin
                state <= S_IDLE;
                status <= ST_DRDY | ST_DSC;
            end else begin
                lba <= lba + 28'd1;
                remaining <= remaining - 9'd1;
                state <= S_DATA_OUT;
                status <= ST_DSC | ST_DRQ;
            end
        end
        default: ;
        endcase
    end
end

endmodule
