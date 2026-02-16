//============================================================================
// twiddle_rom.v — Twiddle factor ROM for 64-point FFT
//============================================================================
// Stores W_N^k = cos(2πk/64) - j·sin(2πk/64) in Q1.15 format
// Only 32 entries needed (W_64^0 .. W_64^31) due to symmetry
//============================================================================

module twiddle_rom (
    input  wire [4:0]  addr,      // 0..31
    output reg  [15:0] tw_re,     // cos component, Q1.15
    output reg  [15:0] tw_im      // -sin component, Q1.15
);

    // Q1.15: 1.0 = 32767 (0x7FFF), -1.0 = -32768 (0x8000)
    // W_64^k = cos(2*pi*k/64) - j*sin(2*pi*k/64)
    always @(*) begin
        case (addr)
            5'd0:  begin tw_re = 16'h7FFF; tw_im = 16'h0000; end // W0:  1.00000,  0.00000
            5'd1:  begin tw_re = 16'h7F62; tw_im = 16'hF374; end // W1:  0.99518, -0.09802
            5'd2:  begin tw_re = 16'h7D8A; tw_im = 16'hE707; end // W2:  0.98079, -0.19509
            5'd3:  begin tw_re = 16'h7A7D; tw_im = 16'hDAD8; end // W3:  0.95694, -0.29028
            5'd4:  begin tw_re = 16'h7642; tw_im = 16'hCF04; end // W4:  0.92388, -0.38268
            5'd5:  begin tw_re = 16'h70E3; tw_im = 16'hC3A9; end // W5:  0.88192, -0.47140
            5'd6:  begin tw_re = 16'h6A6E; tw_im = 16'hB8E3; end // W6:  0.83147, -0.55557
            5'd7:  begin tw_re = 16'h62F2; tw_im = 16'hAECC; end // W7:  0.77301, -0.63439
            5'd8:  begin tw_re = 16'h5A82; tw_im = 16'hA57E; end // W8:  0.70711, -0.70711
            5'd9:  begin tw_re = 16'h5134; tw_im = 16'h9D0E; end // W9:  0.63439, -0.77301
            5'd10: begin tw_re = 16'h471D; tw_im = 16'h9592; end // W10: 0.55557, -0.83147
            5'd11: begin tw_re = 16'h3C57; tw_im = 16'h8F1D; end // W11: 0.47140, -0.88192
            5'd12: begin tw_re = 16'h30FC; tw_im = 16'h89BE; end // W12: 0.38268, -0.92388
            5'd13: begin tw_re = 16'h2528; tw_im = 16'h8583; end // W13: 0.29028, -0.95694
            5'd14: begin tw_re = 16'h18F9; tw_im = 16'h8276; end // W14: 0.19509, -0.98079
            5'd15: begin tw_re = 16'h0C8C; tw_im = 16'h809E; end // W15: 0.09802, -0.99518
            5'd16: begin tw_re = 16'h0000; tw_im = 16'h8000; end // W16: 0.00000, -1.00000
            5'd17: begin tw_re = 16'hF374; tw_im = 16'h809E; end // W17:-0.09802, -0.99518
            5'd18: begin tw_re = 16'hE707; tw_im = 16'h8276; end // W18:-0.19509, -0.98079
            5'd19: begin tw_re = 16'hDAD8; tw_im = 16'h8583; end // W19:-0.29028, -0.95694
            5'd20: begin tw_re = 16'hCF04; tw_im = 16'h89BE; end // W20:-0.38268, -0.92388
            5'd21: begin tw_re = 16'hC3A9; tw_im = 16'h8F1D; end // W21:-0.47140, -0.88192
            5'd22: begin tw_re = 16'hB8E3; tw_im = 16'h9592; end // W22:-0.55557, -0.83147
            5'd23: begin tw_re = 16'hAECC; tw_im = 16'h9D0E; end // W23:-0.63439, -0.77301
            5'd24: begin tw_re = 16'hA57E; tw_im = 16'hA57E; end // W24:-0.70711, -0.70711
            5'd25: begin tw_re = 16'h9D0E; tw_im = 16'hAECC; end // W25:-0.77301, -0.63439
            5'd26: begin tw_re = 16'h9592; tw_im = 16'hB8E3; end // W26:-0.83147, -0.55557
            5'd27: begin tw_re = 16'h8F1D; tw_im = 16'hC3A9; end // W27:-0.88192, -0.47140
            5'd28: begin tw_re = 16'h89BE; tw_im = 16'hCF04; end // W28:-0.92388, -0.38268
            5'd29: begin tw_re = 16'h8583; tw_im = 16'hDAD8; end // W29:-0.95694, -0.29028
            5'd30: begin tw_re = 16'h8276; tw_im = 16'hE707; end // W30:-0.98079, -0.19509
            5'd31: begin tw_re = 16'h809E; tw_im = 16'hF374; end // W31:-0.99518, -0.09802
            default: begin tw_re = 16'h7FFF; tw_im = 16'h0000; end
        endcase
    end

endmodule
