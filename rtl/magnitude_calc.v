//============================================================================
// magnitude_calc.v — Magnitude Calculator for FFT Output
//============================================================================
// Computes |X[k]| = sqrt(Re² + Im²) using the alpha-max-beta-min
// approximation for low resource usage:
//   |X| ≈ max(|Re|,|Im|) + 0.375 * min(|Re|,|Im|)
// Max error ~3.5%, which is acceptable for display purposes.
// 2-cycle pipeline latency.
//============================================================================

module magnitude_calc (
    input  wire        clk,
    input  wire        rst,
    // Input from FFT
    input  wire signed [15:0] in_re,
    input  wire signed [15:0] in_im,
    input  wire [5:0]  in_idx,
    input  wire        in_valid,
    // Output magnitude
    output reg  [15:0] out_mag,
    output reg  [5:0]  out_idx,
    output reg         out_valid
);

    // Stage 1: absolute values and compare
    reg [15:0] abs_re, abs_im;
    reg [15:0] s1_max, s1_min;
    reg [5:0]  s1_idx;
    reg        s1_valid;

    always @(posedge clk) begin
        if (rst) begin
            s1_valid <= 0;
        end else begin
            s1_valid <= in_valid;
            s1_idx   <= in_idx;

            abs_re = (in_re[15]) ? (~in_re + 1) : in_re;
            abs_im = (in_im[15]) ? (~in_im + 1) : in_im;

            if (abs_re >= abs_im) begin
                s1_max <= abs_re;
                s1_min <= abs_im;
            end else begin
                s1_max <= abs_im;
                s1_min <= abs_re;
            end
        end
    end

    // Stage 2: alpha*max + beta*min
    // alpha = 1, beta = 3/8 = 0.375
    // beta * min ≈ (min >> 2) + (min >> 3) = min * (1/4 + 1/8) = 0.375
    always @(posedge clk) begin
        if (rst) begin
            out_valid <= 0;
        end else begin
            out_valid <= s1_valid;
            out_idx   <= s1_idx;
            out_mag   <= s1_max + (s1_min >> 2) + (s1_min >> 3);
        end
    end

endmodule
