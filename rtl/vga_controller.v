//============================================================================
// vga_controller.v — VGA 640×480 @ 60Hz with FFT Bar Renderer
//============================================================================
// Pixel clock: 25.175 MHz (25 MHz acceptable)
//
// VGA Timing (640×480 @ 60Hz):
//   H: 640 visible + 16 front porch + 96 sync + 48 back porch = 800 total
//   V: 480 visible + 10 front porch +  2 sync + 33 back porch = 525 total
//
// Display layout:
//   32 vertical bars (one per FFT bin 0..31, DC + positive frequencies)
//   Each bar is 20 pixels wide × up to 400 pixels tall
//   Bar height proportional to FFT magnitude
//   Color: green gradient (brighter = taller)
//============================================================================

module vga_controller (
    input  wire        clk_25mhz,    // 25 MHz pixel clock
    input  wire        rst,
    // FFT magnitude read port
    output reg  [4:0]  bar_idx,      // Which bin to read (0..31)
    input  wire [15:0] bar_mag,      // Magnitude for that bin
    // VGA output
    output reg  [3:0]  vga_r,
    output reg  [3:0]  vga_g,
    output reg  [3:0]  vga_b,
    output wire        vga_hs,
    output wire        vga_vs
);

    // ---------------------------------------------------------------
    // VGA timing parameters
    // ---------------------------------------------------------------
    localparam H_VISIBLE   = 640;
    localparam H_FRONT     = 16;
    localparam H_SYNC      = 96;
    localparam H_BACK      = 48;
    localparam H_TOTAL     = 800;

    localparam V_VISIBLE   = 480;
    localparam V_FRONT     = 10;
    localparam V_SYNC      = 2;
    localparam V_BACK      = 33;
    localparam V_TOTAL     = 525;

    // ---------------------------------------------------------------
    // Bar display parameters
    // ---------------------------------------------------------------
    localparam NUM_BARS    = 32;
    localparam BAR_WIDTH   = 20;     // pixels per bar
    localparam BAR_MAX_H   = 400;    // max bar height in pixels
    localparam BAR_BASE_Y  = 440;    // bottom of bars (y coordinate)
    localparam BAR_START_X = 0;      // left edge of first bar

    // ---------------------------------------------------------------
    // Pixel counters
    // ---------------------------------------------------------------
    reg [9:0] h_cnt;
    reg [9:0] v_cnt;

    always @(posedge clk_25mhz) begin
        if (rst) begin
            h_cnt <= 0;
            v_cnt <= 0;
        end else begin
            if (h_cnt == H_TOTAL - 1) begin
                h_cnt <= 0;
                if (v_cnt == V_TOTAL - 1)
                    v_cnt <= 0;
                else
                    v_cnt <= v_cnt + 1;
            end else begin
                h_cnt <= h_cnt + 1;
            end
        end
    end

    // ---------------------------------------------------------------
    // Sync signals (active low)
    // ---------------------------------------------------------------
    assign vga_hs = ~((h_cnt >= H_VISIBLE + H_FRONT) &&
                       (h_cnt <  H_VISIBLE + H_FRONT + H_SYNC));
    assign vga_vs = ~((v_cnt >= V_VISIBLE + V_FRONT) &&
                       (v_cnt <  V_VISIBLE + V_FRONT + V_SYNC));

    // ---------------------------------------------------------------
    // Active display area
    // ---------------------------------------------------------------
    wire h_active = (h_cnt < H_VISIBLE);
    wire v_active = (v_cnt < V_VISIBLE);
    wire active   = h_active && v_active;

    // ---------------------------------------------------------------
    // Bar magnitude scaling
    // ---------------------------------------------------------------
    // We read bar magnitudes during horizontal blanking.
    // During active video, we use a lookup from stored scaled values.
    // ---------------------------------------------------------------
    reg [8:0] bar_height [0:31];  // Scaled bar heights (0..400)

    // Read and scale magnitudes during vertical blanking
    reg [4:0] scale_idx;
    reg       scaling;
    reg [1:0] scale_phase;

    always @(posedge clk_25mhz) begin
        if (rst) begin
            scale_idx  <= 0;
            scaling    <= 0;
            scale_phase <= 0;
        end else if (v_cnt == V_VISIBLE + V_FRONT + V_SYNC + 1 && h_cnt == 0) begin
            // Start scaling at beginning of vertical back porch
            scale_idx  <= 0;
            scaling    <= 1;
            scale_phase <= 0;
        end else if (scaling) begin
            case (scale_phase)
                0: begin
                    bar_idx     <= scale_idx;
                    scale_phase <= 1;
                end
                1: begin
                    // Scale: height = (mag * BAR_MAX_H) >> 16
                    // Simplified: mag >> 7 (gives 0..511 range, clamp to 400)
                    scale_phase <= 2;
                end
                2: begin
                    begin : scale_block
                        reg [24:0] scaled;
                        scaled = (bar_mag * BAR_MAX_H) >> 16;
                        bar_height[scale_idx] <= (scaled > BAR_MAX_H) ?
                                                  BAR_MAX_H[8:0] : scaled[8:0];
                    end

                    if (scale_idx == 5'd31) begin
                        scaling <= 0;
                    end else begin
                        scale_idx   <= scale_idx + 1;
                        scale_phase <= 0;
                    end
                end
                default: scale_phase <= 0;
            endcase
        end
    end

    // ---------------------------------------------------------------
    // Pixel color generation
    // ---------------------------------------------------------------
    wire [4:0] pixel_bar = h_cnt[9:0] / BAR_WIDTH;  // Which bar (0..31)
    wire [8:0] bar_h     = bar_height[pixel_bar[4:0]];
    wire [9:0] bar_top   = BAR_BASE_Y - bar_h;       // Top of this bar

    // Is pixel inside a bar?
    wire in_bar = active &&
                  (h_cnt < NUM_BARS * BAR_WIDTH) &&
                  (v_cnt >= bar_top) &&
                  (v_cnt <= BAR_BASE_Y);

    // Color gradient: brighter green toward the top of each bar
    wire [8:0] dist_from_top = v_cnt - bar_top;
    wire [3:0] green_intensity = (bar_h == 0) ? 4'd0 :
                                 4'd15 - ((dist_from_top * 12) / bar_h);

    // Bar border (1 pixel gap between bars)
    wire bar_border = (h_cnt % BAR_WIDTH == 0) || (h_cnt % BAR_WIDTH == BAR_WIDTH - 1);

    always @(posedge clk_25mhz) begin
        if (!active) begin
            vga_r <= 4'd0;
            vga_g <= 4'd0;
            vga_b <= 4'd0;
        end else if (in_bar && !bar_border) begin
            // Green bar with slight blue tint at top
            vga_r <= (green_intensity > 4'd12) ? 4'd2 : 4'd0;
            vga_g <= green_intensity;
            vga_b <= (green_intensity > 4'd10) ? 4'd4 : 4'd1;
        end else if (in_bar && bar_border) begin
            // Dark border between bars
            vga_r <= 4'd0;
            vga_g <= 4'd2;
            vga_b <= 4'd0;
        end else begin
            // Background: dark blue-black
            vga_r <= 4'd0;
            vga_g <= 4'd0;
            vga_b <= 4'd1;
        end
    end

endmodule
