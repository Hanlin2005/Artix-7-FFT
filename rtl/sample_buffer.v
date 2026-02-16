//============================================================================
// sample_buffer.v — Ping-Pong Sample Buffer (64 samples)
//============================================================================
// Collects 64 ADC samples, then signals the FFT to process them.
// Uses a simple double-buffer scheme:
//   - Write side: collects incoming samples into buffer A or B
//   - Read side: FFT reads from the other buffer
// frame_rdy pulses high for 1 clock when a complete frame is available.
//============================================================================

module sample_buffer (
    input  wire        clk,
    input  wire        rst,
    // Write port (from XADC)
    input  wire [15:0] din,
    input  wire        din_valid,
    // Read port (from FFT engine)
    input  wire [5:0]  rd_addr,
    output wire [15:0] rd_data,
    // Status
    output reg         frame_rdy     // Pulse: new frame ready to process
);

    // ---------------------------------------------------------------
    // Dual buffers
    // ---------------------------------------------------------------
    reg [15:0] buf_a [0:63];
    reg [15:0] buf_b [0:63];

    reg [5:0]  wr_ptr;        // Write pointer (0..63)
    reg        wr_sel;        // 0 = writing to A, 1 = writing to B

    // ---------------------------------------------------------------
    // Write side
    // ---------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            wr_ptr    <= 0;
            wr_sel    <= 0;
            frame_rdy <= 0;
        end else begin
            frame_rdy <= 0;

            if (din_valid) begin
                if (wr_sel == 0)
                    buf_a[wr_ptr] <= din;
                else
                    buf_b[wr_ptr] <= din;

                if (wr_ptr == 6'd63) begin
                    wr_ptr    <= 0;
                    wr_sel    <= ~wr_sel;    // Swap buffers
                    frame_rdy <= 1;          // Signal FFT
                end else begin
                    wr_ptr <= wr_ptr + 1;
                end
            end
        end
    end

    // ---------------------------------------------------------------
    // Read side: FFT reads from the buffer NOT being written
    // ---------------------------------------------------------------
    assign rd_data = (wr_sel == 0) ? buf_b[rd_addr] : buf_a[rd_addr];

endmodule
