//============================================================================
// butterfly.v — Radix-2 DIT Butterfly Unit
//============================================================================
// Computes:
//   A' = A + W * B
//   B' = A - W * B
// All values in Q1.15 fixed-point (16-bit signed).
// Multiplication produces Q2.30, truncated back to Q1.15 with saturation.
//============================================================================

module butterfly (
    input  wire        clk,
    input  wire        en,           // Pipeline enable
    // Input pair
    input  wire signed [15:0] ar,    // A real
    input  wire signed [15:0] ai,    // A imaginary
    input  wire signed [15:0] br,    // B real
    input  wire signed [15:0] bi,    // B imaginary
    // Twiddle factor
    input  wire signed [15:0] wr,    // W real  (cos)
    input  wire signed [15:0] wi,    // W imag  (-sin)
    // Output pair (2-cycle latency)
    output reg  signed [15:0] xr,    // A' real
    output reg  signed [15:0] xi,    // A' imaginary
    output reg  signed [15:0] yr,    // B' real
    output reg  signed [15:0] yi,    // B' imaginary
    output reg                valid
);

    // Stage 1: multiply
    reg signed [31:0] prod_re, prod_im;
    reg signed [15:0] ar_d, ai_d;
    reg               en_d;

    always @(posedge clk) begin
        if (en) begin
            // W * B = (wr*br - wi*bi) + j*(wr*bi + wi*br)
            prod_re <= (wr * br - wi * bi);
            prod_im <= (wr * bi + wi * br);
            ar_d    <= ar;
            ai_d    <= ai;
        end
        en_d <= en;
    end

    // Stage 2: add/subtract with saturation
    // Q2.30 product >> 15 → Q1.15 (take bits [30:15])
    wire signed [16:0] wb_re = prod_re[30:15];
    wire signed [16:0] wb_im = prod_im[30:15];

    wire signed [16:0] sum_re = {ar_d[15], ar_d} + wb_re;
    wire signed [16:0] sum_im = {ai_d[15], ai_d} + wb_im;
    wire signed [16:0] dif_re = {ar_d[15], ar_d} - wb_re;
    wire signed [16:0] dif_im = {ai_d[15], ai_d} - wb_im;

    // Saturation to 16-bit signed
    function [15:0] sat16;
        input signed [16:0] val;
        begin
            if (val > 17'sd32767)
                sat16 = 16'h7FFF;
            else if (val < -17'sd32768)
                sat16 = 16'h8000;
            else
                sat16 = val[15:0];
        end
    endfunction

    always @(posedge clk) begin
        if (en_d) begin
            xr <= sat16(sum_re);
            xi <= sat16(sum_im);
            yr <= sat16(dif_re);
            yi <= sat16(dif_im);
        end
        valid <= en_d;
    end

endmodule
