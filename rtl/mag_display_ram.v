//============================================================================
// mag_display_ram.v — Dual-Port RAM for FFT Magnitude Display
//============================================================================
// 32 entries × 16 bits: stores magnitude for bins 0..31
// Write port: updated by magnitude calculator (100 MHz domain)
// Read port: accessed by VGA bar renderer (25 MHz domain)
// Uses simple dual-port RAM with clock-domain crossing handled
// by treating writes as atomic and reads as sampling.
//============================================================================

module mag_display_ram (
    input  wire        clk,
    // Write port
    input  wire        wr_en,
    input  wire [4:0]  wr_addr,
    input  wire [15:0] wr_data,
    // Read port
    input  wire [4:0]  rd_addr,
    output reg  [15:0] rd_data
);

    reg [15:0] mem [0:31];

    // Initialize to zero
    integer i;
    initial begin
        for (i = 0; i < 32; i = i + 1)
            mem[i] = 16'd0;
    end

    // Write port (synchronous)
    always @(posedge clk) begin
        if (wr_en)
            mem[wr_addr] <= wr_data;
    end

    // Read port (synchronous)
    always @(posedge clk) begin
        rd_data <= mem[rd_addr];
    end

endmodule
