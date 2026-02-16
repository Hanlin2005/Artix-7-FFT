//============================================================================
// clk_wiz_25mhz.v — Clock Generator: 100 MHz → 25 MHz
//============================================================================
// Uses Artix-7 MMCM primitive to generate 25 MHz pixel clock from
// the 100 MHz board oscillator.
//
// MMCM Configuration:
//   VCO = 100 MHz × (10/1) = 1000 MHz
//   CLKOUT0 = 1000 MHz / 40 = 25.0 MHz
//   (25.0 vs 25.175 MHz → 0.7% error, within VGA tolerance)
//============================================================================

module clk_wiz_25mhz (
    input  wire clk_in,       // 100 MHz input
    input  wire rst,
    output wire clk_25mhz,    // 25 MHz output
    output wire locked
);

    wire clkfb;
    wire clk_25_unbuf;

    MMCME2_BASE #(
        .BANDWIDTH       ("OPTIMIZED"),
        .CLKFBOUT_MULT_F (10.0),     // VCO = 100 * 10 = 1000 MHz
        .CLKFBOUT_PHASE  (0.0),
        .CLKIN1_PERIOD   (10.0),     // 100 MHz = 10 ns
        .CLKOUT0_DIVIDE_F(40.0),     // 1000 / 40 = 25 MHz
        .CLKOUT0_DUTY_CYCLE(0.5),
        .CLKOUT0_PHASE   (0.0),
        .DIVCLK_DIVIDE   (1),
        .REF_JITTER1     (0.010),
        .STARTUP_WAIT    ("FALSE")
    ) u_mmcm (
        .CLKOUT0  (clk_25_unbuf),
        .CLKOUT0B (),
        .CLKOUT1  (),
        .CLKOUT1B (),
        .CLKOUT2  (),
        .CLKOUT2B (),
        .CLKOUT3  (),
        .CLKOUT3B (),
        .CLKOUT4  (),
        .CLKOUT5  (),
        .CLKOUT6  (),
        .CLKFBOUT (clkfb),
        .CLKFBOUTB(),
        .LOCKED   (locked),
        .CLKIN1   (clk_in),
        .PWRDWN   (1'b0),
        .RST      (rst),
        .CLKFBIN  (clkfb)
    );

    // Global clock buffer for distribution
    BUFG u_bufg (
        .I (clk_25_unbuf),
        .O (clk_25mhz)
    );

endmodule
