module ssfm_vdp (
    input  wire        clk_cpu,
    input  wire        clk_vdp,
    input  wire        reset,

    // One clock early in the CPU cycle, after the address is stable.
    // The CPU cannot wait: a read must finish before E falls.
    input  wire        cpu_access,
    input  wire        cpu_write,
    input  wire [1:0]  cpu_port,
    input  wire [7:0]  cpu_data,
    output reg  [7:0]  cpu_response,
    output wire        cpu_nmi,

    output wire        video_ce,
    output reg  [22:0] video
);

// One request crosses to the VDP clock at a time. Its payload stays
// stable until the acknowledge comes back. A second access that comes
// before the acknowledge waits in one holding register.
reg cpu_token, cpu_pending;
reg cpu_write_latched;
reg [1:0] cpu_port_latched;
reg [7:0] cpu_data_latched;
reg next_valid, next_write;
reg [1:0] next_port;
reg [7:0] next_data;
reg vdp_ack;
reg [7:0] vdp_response;
wire vdp_nmi;
(* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg [1:0] ack_sync, nmi_sync;

assign cpu_nmi = nmi_sync[1];

wire cpu_acked = cpu_pending && ack_sync[1] == cpu_token;

always @(posedge clk_cpu) begin
    if (reset) begin
        cpu_token <= 0;
        cpu_pending <= 0;
        next_valid <= 0;
        cpu_response <= 8'hff;
        ack_sync <= 0;
        nmi_sync <= 0;
    end else begin
        ack_sync <= {ack_sync[0], vdp_ack};
        nmi_sync <= {nmi_sync[0], vdp_nmi};
        if (cpu_acked) begin
            cpu_response <= vdp_response;
            if (next_valid) begin
                cpu_token <= !cpu_token;
                cpu_write_latched <= next_write;
                cpu_port_latched <= next_port;
                cpu_data_latched <= next_data;
                next_valid <= 0;
            end else
                cpu_pending <= 0;
        end
        if (cpu_access) begin
            if (!cpu_pending || (cpu_acked && !next_valid)) begin
                cpu_token <= !cpu_token;
                cpu_pending <= 1;
                cpu_write_latched <= cpu_write;
                cpu_port_latched <= cpu_port;
                cpu_data_latched <= cpu_data;
            end else begin
                next_valid <= 1;
                next_write <= cpu_write;
                next_port <= cpu_port;
                next_data <= cpu_data;
            end
        end
    end
end

(* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg [1:0] reset_vdp;
always @(posedge clk_vdp or posedge reset) begin
    if (reset) reset_vdp <= 2'b11;
    else reset_vdp <= {reset_vdp[0], 1'b0};
end
wire vdp_reset = reset_vdp[1];

(* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg [1:0] request_sync;
reg [1:0] vdp_bus_state;
reg vdp_request;
reg vdp_write;
reg [1:0] vdp_port;
reg [7:0] vdp_data;
wire [7:0] vdp_dout;

always @(posedge clk_vdp) begin
    if (vdp_reset) begin
        request_sync <= 0;
        vdp_ack <= 0;
        vdp_response <= 8'hff;
        vdp_request <= 0;
        vdp_bus_state <= 0;
    end else begin
        request_sync <= {request_sync[0], cpu_token};
        case (vdp_bus_state)
            2'd0: if (request_sync[1] != vdp_ack) begin
                vdp_port <= cpu_port_latched;
                vdp_write <= cpu_write_latched;
                vdp_data <= cpu_data_latched;
                vdp_request <= 1;
                vdp_bus_state <= 2'd1;
            end
            2'd1: begin
                vdp_request <= 0;
                vdp_bus_state <= 2'd2;
            end
            2'd2: begin
                vdp_response <= vdp_dout;
                vdp_ack <= request_sync[1];
                vdp_bus_state <= 2'd0;
            end
            default: vdp_bus_state <= 2'd0;
        endcase
    end
end

wire [16:0] vram_address;
wire [7:0] vram_write_data;
wire vram_we_n;
wire pixel_high, pixel_low;
wire [5:0] red, green, blue;
wire hsync_n, vsync_n, hblank, vblank, field;
wire int_n;
assign vdp_nmi = !int_n;

(* ramstyle = "M10K" *) reg [7:0] vram_lo [0:65535];
(* ramstyle = "M10K" *) reg [7:0] vram_hi [0:65535];
reg [7:0] vram_read_lo, vram_read_hi;
always @(posedge clk_vdp) begin
    if (!vram_we_n && pixel_low && !vram_address[16])
        vram_lo[vram_address[15:0]] <= vram_write_data;
    if (!vram_we_n && pixel_low && vram_address[16])
        vram_hi[vram_address[15:0]] <= vram_write_data;
    vram_read_lo <= vram_lo[vram_address[15:0]];
    vram_read_hi <= vram_hi[vram_address[15:0]];
end

VDP vdp (
    .CLK21M(clk_vdp), .RESET(vdp_reset),
    .REQ(vdp_request), .ACK(), .WRT(vdp_write),
    .ADR({14'd0, vdp_port}), .DBI(vdp_dout), .DBO(vdp_data), .INT_N(int_n),
    .PRAMOE_N(), .PRAMWE_N(vram_we_n), .PRAMADR(vram_address),
    .PRAMDBI({vram_read_hi, vram_read_lo}), .PRAMDBO(vram_write_data),
    .VDPSPEEDMODE(1'b0), .CENTERYJK_R25_N(1'b0),
    .PVIDEOR(red), .PVIDEOG(green), .PVIDEOB(blue), .PVIDEODE(),
    .PVIDEOHS_N(hsync_n), .PVIDEOVS_N(vsync_n), .PVIDEOCS_N(),
    .PVIDEODHCLK(pixel_high), .PVIDEODLCLK(pixel_low),
    .HBLANK(hblank), .VBLANK(vblank), .PVIDEOIL(), .PVIDEOF1(field),
    .NTSC_PAL_TYPE(1'b1), .FORCED_V_MODE(1'b0), .BORDER(1'b0),
    .VDP_ID(5'b00010), .OFFSET_Y(7'd0), .VR_MODE()
);

// Transfer each V9958 pixel and its sync flags together. A pixel
// lasts two VDP clocks, more than five cycles of the Dragon clock.
reg old_high, aligned_hblank;
reg vdp_pixel_token;
reg [22:0] vdp_pixel;
always @(posedge clk_vdp) begin
    if (vdp_reset) begin
        old_high <= 0;
        aligned_hblank <= 1;
        vdp_pixel_token <= 0;
        vdp_pixel <= {18'd0, 5'b00110};
    end else begin
        old_high <= pixel_high;
        if (hblank) aligned_hblank <= 1;
        else if (pixel_high && pixel_low) aligned_hblank <= 0;

        if (old_high && !pixel_high) begin
            vdp_pixel <= {red, green, blue, !hsync_n, !vsync_n, aligned_hblank, vblank, field};
            vdp_pixel_token <= !vdp_pixel_token;
        end
    end
end

(* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg [1:0] pixel_sync;
reg pixel_seen, pixel_enable;
assign video_ce = pixel_enable;
always @(posedge clk_cpu) begin
    if (reset) begin
        pixel_sync <= 0;
        pixel_seen <= 0;
        pixel_enable <= 0;
        video <= {18'd0, 5'b00110};
    end else begin
        pixel_sync <= {pixel_sync[0], vdp_pixel_token};
        pixel_seen <= pixel_sync[1];
        pixel_enable <= pixel_sync[1] != pixel_seen;
        if (pixel_sync[1] != pixel_seen) video <= vdp_pixel;
    end
end

endmodule
