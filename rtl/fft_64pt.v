//============================================================================
// fft_64pt.v — 64-Point Radix-2 DIT FFT Engine
//============================================================================
// In-place computation using dual-port BRAM.
// 6 stages × 32 butterflies/stage = 192 butterfly operations.
// Input is real-only (imaginary = 0), stored in bit-reversed order.
// Q1.15 fixed-point throughout.
//============================================================================

module fft_64pt (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,        // Pulse: begin FFT on new frame
    // Sample buffer read port
    output reg  [5:0]  din_addr,
    input  wire [15:0] din_data,
    // Output port — streams 64 bins sequentially
    output reg  [15:0] out_re,
    output reg  [15:0] out_im,
    output reg  [5:0]  out_idx,
    output reg         out_valid,
    output reg         done
);

    // ---------------------------------------------------------------
    // Bit-reversal function for 6-bit index
    // ---------------------------------------------------------------
    function [5:0] bitrev6;
        input [5:0] x;
        begin
            bitrev6 = {x[0], x[1], x[2], x[3], x[4], x[5]};
        end
    endfunction

    // ---------------------------------------------------------------
    // Internal working memory (dual-port): 64 complex samples
    // ---------------------------------------------------------------
    reg signed [15:0] mem_re [0:63];
    reg signed [15:0] mem_im [0:63];

    // ---------------------------------------------------------------
    // FSM States
    // ---------------------------------------------------------------
    localparam S_IDLE    = 3'd0;
    localparam S_LOAD    = 3'd1;   // Load samples from buffer (bit-reversed)
    localparam S_BFLY    = 3'd2;   // Execute butterfly stages
    localparam S_WAIT    = 3'd3;   // Wait for butterfly result
    localparam S_WRITE   = 3'd4;   // Write butterfly result
    localparam S_OUTPUT  = 3'd5;   // Stream results out

    reg [2:0] state;

    // Stage & butterfly counters
    reg [2:0] stage;          // 0..5 (6 stages)
    reg [4:0] bfly_cnt;       // 0..31 (32 butterflies per stage)
    reg [5:0] load_cnt;       // 0..63 (sample load counter)
    reg [5:0] out_cnt;        // 0..63 (output counter)

    // Butterfly I/O
    reg        bfly_en;
    reg signed [15:0] bfly_ar, bfly_ai, bfly_br, bfly_bi;
    reg signed [15:0] bfly_wr, bfly_wi;
    wire signed [15:0] bfly_xr, bfly_xi, bfly_yr, bfly_yi;
    wire       bfly_valid;

    // Address computation for butterfly pairs
    wire [5:0] half_size  = 6'd1 << stage;          // 1,2,4,8,16,32
    wire [5:0] full_size  = 6'd1 << (stage + 1);    // 2,4,8,16,32,64
    wire [5:0] group      = bfly_cnt >> stage;       // Which group
    wire [5:0] pair       = bfly_cnt & (half_size - 1); // Position within group

    wire [5:0] idx_a = group * full_size + pair;
    wire [5:0] idx_b = idx_a + half_size;

    // Twiddle factor address: k * (32 >> stage)
    wire [4:0] tw_addr = pair * (5'd16 >> stage);

    // Twiddle ROM
    wire signed [15:0] tw_re, tw_im;
    twiddle_rom u_tw_rom (
        .addr  (tw_addr),
        .tw_re (tw_re),
        .tw_im (tw_im)
    );

    // Butterfly unit
    butterfly u_bfly (
        .clk   (clk),
        .en    (bfly_en),
        .ar    (bfly_ar),
        .ai    (bfly_ai),
        .br    (bfly_br),
        .bi    (bfly_bi),
        .wr    (bfly_wr),
        .wi    (bfly_wi),
        .xr    (bfly_xr),
        .xi    (bfly_xi),
        .yr    (bfly_yr),
        .yi    (bfly_yi),
        .valid (bfly_valid)
    );

    // Save butterfly addresses for writeback
    reg [5:0] wb_idx_a, wb_idx_b;
    reg [5:0] wb_idx_a_d, wb_idx_b_d;

    // ---------------------------------------------------------------
    // Main FSM
    // ---------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            state     <= S_IDLE;
            stage     <= 0;
            bfly_cnt  <= 0;
            load_cnt  <= 0;
            out_cnt   <= 0;
            bfly_en   <= 0;
            out_valid <= 0;
            done      <= 0;
            din_addr  <= 0;
        end else begin
            bfly_en   <= 0;
            out_valid <= 0;
            done      <= 0;

            case (state)
                // ----- IDLE: wait for start -----
                S_IDLE: begin
                    if (start) begin
                        load_cnt <= 0;
                        din_addr <= bitrev6(6'd0);
                        state    <= S_LOAD;
                    end
                end

                // ----- LOAD: read 64 samples in bit-reversed order -----
                S_LOAD: begin
                    mem_re[load_cnt] <= din_data;
                    mem_im[load_cnt] <= 16'd0;

                    if (load_cnt == 6'd63) begin
                        state    <= S_BFLY;
                        stage    <= 0;
                        bfly_cnt <= 0;
                    end else begin
                        load_cnt <= load_cnt + 1;
                        din_addr <= bitrev6(load_cnt + 1);
                    end
                end

                // ----- BFLY: issue butterfly operations -----
                S_BFLY: begin
                    bfly_ar <= mem_re[idx_a];
                    bfly_ai <= mem_im[idx_a];
                    bfly_br <= mem_re[idx_b];
                    bfly_bi <= mem_im[idx_b];
                    bfly_wr <= tw_re;
                    bfly_wi <= tw_im;
                    bfly_en <= 1;

                    wb_idx_a <= idx_a;
                    wb_idx_b <= idx_b;

                    state <= S_WAIT;
                end

                // ----- WAIT: pipeline delay for butterfly (2 cycles) -----
                S_WAIT: begin
                    wb_idx_a_d <= wb_idx_a;
                    wb_idx_b_d <= wb_idx_b;
                    if (bfly_valid) begin
                        state <= S_WRITE;
                    end
                end

                // ----- WRITE: store butterfly results -----
                S_WRITE: begin
                    mem_re[wb_idx_a_d] <= bfly_xr;
                    mem_im[wb_idx_a_d] <= bfly_xi;
                    mem_re[wb_idx_b_d] <= bfly_yr;
                    mem_im[wb_idx_b_d] <= bfly_yi;

                    if (bfly_cnt == 5'd31) begin
                        bfly_cnt <= 0;
                        if (stage == 3'd5) begin
                            // All stages done
                            out_cnt <= 0;
                            state   <= S_OUTPUT;
                        end else begin
                            stage <= stage + 1;
                            state <= S_BFLY;
                        end
                    end else begin
                        bfly_cnt <= bfly_cnt + 1;
                        state    <= S_BFLY;
                    end
                end

                // ----- OUTPUT: stream results -----
                S_OUTPUT: begin
                    out_re    <= mem_re[out_cnt];
                    out_im    <= mem_im[out_cnt];
                    out_idx   <= out_cnt;
                    out_valid <= 1;

                    if (out_cnt == 6'd63) begin
                        done  <= 1;
                        state <= S_IDLE;
                    end else begin
                        out_cnt <= out_cnt + 1;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
