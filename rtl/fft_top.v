//============================================================================
// fft_top.v — Top-level FFT Visualizer for Nexys A7-100T
//============================================================================
// Integrates: XADC → Sample Buffer → 64-pt FFT → Magnitude → VGA Display
//============================================================================

module fft_top (
    input  wire        clk_100mhz,   // 100 MHz board oscillator
    input  wire        rst_n,         // Active-low reset (BTNC)
    // Analog input
    input  wire        vauxp6,        // XADC analog P (JXADC header)
    input  wire        vauxn6,        // XADC analog N
    // VGA output
    output wire [3:0]  vga_r,
    output wire [3:0]  vga_g,
    output wire [3:0]  vga_b,
    output wire        vga_hs,
    output wire        vga_vs
);

    // ---------------------------------------------------------------
    // Internal signals
    // ---------------------------------------------------------------
    wire        rst = ~rst_n;

    // Clock generation
    wire        clk_25mhz;       // VGA pixel clock
    wire        clk_locked;

    // XADC → sample buffer
    wire [15:0] xadc_sample;      // 12-bit sample, zero-padded to 16-bit Q1.15
    wire        xadc_valid;

    // Sample buffer → FFT
    wire [15:0] buf_data;
    wire [5:0]  buf_addr;
    wire        fft_start;

    // FFT → magnitude
    wire [15:0] fft_re, fft_im;
    wire [5:0]  fft_bin;
    wire        fft_valid;
    wire        fft_done;

    // Magnitude → display
    wire [15:0] mag_data;
    wire [5:0]  mag_addr;
    wire        mag_valid;

    // VGA read port
    wire [4:0]  vga_bar_idx;
    wire [15:0] vga_bar_mag;

    // ---------------------------------------------------------------
    // Clock wizard: 100 MHz → 25.175 MHz (VGA pixel clock)
    // Using MMCM — actual output ≈ 25.0 MHz (acceptable for VGA)
    // ---------------------------------------------------------------
    clk_wiz_25mhz u_clk_wiz (
        .clk_in    (clk_100mhz),
        .rst       (rst),
        .clk_25mhz (clk_25mhz),
        .locked    (clk_locked)
    );

    // ---------------------------------------------------------------
    // XADC Interface (DRP mode) — reads analog channel VAUX6
    // ---------------------------------------------------------------
    xadc_interface u_xadc (
        .clk       (clk_100mhz),
        .rst       (rst),
        .vauxp6    (vauxp6),
        .vauxn6    (vauxn6),
        .sample    (xadc_sample),
        .valid     (xadc_valid)
    );

    // ---------------------------------------------------------------
    // Sample Buffer — collects 64 samples, ping-pong handoff to FFT
    // ---------------------------------------------------------------
    sample_buffer u_sample_buf (
        .clk       (clk_100mhz),
        .rst       (rst),
        .din       (xadc_sample),
        .din_valid (xadc_valid),
        .rd_addr   (buf_addr),
        .rd_data   (buf_data),
        .frame_rdy (fft_start)
    );

    // ---------------------------------------------------------------
    // 64-Point Radix-2 DIT FFT Engine
    // ---------------------------------------------------------------
    fft_64pt u_fft (
        .clk       (clk_100mhz),
        .rst       (rst),
        .start     (fft_start),
        .din_addr  (buf_addr),
        .din_data  (buf_data),
        .out_re    (fft_re),
        .out_im    (fft_im),
        .out_idx   (fft_bin),
        .out_valid (fft_valid),
        .done      (fft_done)
    );

    // ---------------------------------------------------------------
    // Magnitude Calculator: |X[k]| ≈ sqrt(Re² + Im²)
    // ---------------------------------------------------------------
    magnitude_calc u_mag (
        .clk       (clk_100mhz),
        .rst       (rst),
        .in_re     (fft_re),
        .in_im     (fft_im),
        .in_idx    (fft_bin),
        .in_valid  (fft_valid),
        .out_mag   (mag_data),
        .out_idx   (mag_addr),
        .out_valid (mag_valid)
    );

    // ---------------------------------------------------------------
    // Magnitude Display RAM — written by mag calc, read by VGA
    // ---------------------------------------------------------------
    mag_display_ram u_mag_ram (
        .clk       (clk_100mhz),
        // Write port (from magnitude calculator)
        .wr_en     (mag_valid),
        .wr_addr   (mag_addr[4:0]),  // 32 bins (DC + positive freqs)
        .wr_data   (mag_data),
        // Read port (from VGA bar renderer)
        .rd_addr   (vga_bar_idx),
        .rd_data   (vga_bar_mag)
    );

    // ---------------------------------------------------------------
    // VGA Controller + Spectrum Bar Renderer
    // ---------------------------------------------------------------
    vga_controller u_vga (
        .clk_25mhz (clk_25mhz),
        .rst       (rst | ~clk_locked),
        // Bar magnitude input
        .bar_idx   (vga_bar_idx),
        .bar_mag   (vga_bar_mag),
        // VGA signals
        .vga_r     (vga_r),
        .vga_g     (vga_g),
        .vga_b     (vga_b),
        .vga_hs    (vga_hs),
        .vga_vs    (vga_vs)
    );

endmodule
