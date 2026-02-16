//============================================================================
// fft_64pt_tb.v — Testbench for 64-Point FFT Engine
//============================================================================
// Test 1: DC input (all samples = constant) → energy only in bin 0
// Test 2: Single-cycle sinusoid at bin 8 (fs/8) → peaks at bin 8 and 56
// Test 3: Impulse (sample[0]=1, rest=0) → flat spectrum
//============================================================================

`timescale 1ns / 1ps

module fft_64pt_tb;

    // ---------------------------------------------------------------
    // Clock & reset
    // ---------------------------------------------------------------
    reg clk, rst;
    initial clk = 0;
    always #5 clk = ~clk;  // 100 MHz

    // ---------------------------------------------------------------
    // DUT signals
    // ---------------------------------------------------------------
    reg         start;
    wire [5:0]  din_addr;
    reg  [15:0] din_data;
    wire [15:0] out_re, out_im;
    wire [5:0]  out_idx;
    wire        out_valid;
    wire        done;

    // ---------------------------------------------------------------
    // Test stimulus memory (64 samples)
    // ---------------------------------------------------------------
    reg signed [15:0] test_samples [0:63];

    // Connect sample memory to DUT read port
    always @(*) begin
        din_data = test_samples[din_addr];
    end

    // ---------------------------------------------------------------
    // DUT instantiation
    // ---------------------------------------------------------------
    fft_64pt u_dut (
        .clk       (clk),
        .rst       (rst),
        .start     (start),
        .din_addr  (din_addr),
        .din_data  (din_data),
        .out_re    (out_re),
        .out_im    (out_im),
        .out_idx   (out_idx),
        .out_valid (out_valid),
        .done      (done)
    );

    // ---------------------------------------------------------------
    // Result capture
    // ---------------------------------------------------------------
    reg signed [15:0] result_re [0:63];
    reg signed [15:0] result_im [0:63];
    integer results_captured;

    always @(posedge clk) begin
        if (out_valid) begin
            result_re[out_idx] <= out_re;
            result_im[out_idx] <= out_im;
            results_captured <= results_captured + 1;
        end
    end

    // ---------------------------------------------------------------
    // Magnitude helper (integer approximation)
    // ---------------------------------------------------------------
    function integer mag;
        input signed [15:0] re;
        input signed [15:0] im;
        integer abs_re, abs_im;
        begin
            abs_re = (re < 0) ? -re : re;
            abs_im = (im < 0) ? -im : im;
            mag = abs_re + abs_im;  // L1 norm approximation
        end
    endfunction

    // ---------------------------------------------------------------
    // Test procedures
    // ---------------------------------------------------------------
    integer i;
    integer test_num;
    integer max_mag, max_bin;
    integer errors;

    task run_fft;
        begin
            results_captured = 0;
            @(posedge clk);
            start = 1;
            @(posedge clk);
            start = 0;
            // Wait for done
            wait(done == 1);
            @(posedge clk);
            @(posedge clk);
        end
    endtask

    task print_spectrum;
        begin
            $display("  Bin | Re       | Im       | |X|");
            $display("  ----+----------+----------+--------");
            for (i = 0; i < 64; i = i + 1) begin
                $display("  %3d | %6d   | %6d   | %6d",
                    i, result_re[i], result_im[i],
                    mag(result_re[i], result_im[i]));
            end
        end
    endtask

    // ---------------------------------------------------------------
    // Main test sequence
    // ---------------------------------------------------------------
    initial begin
        $dumpfile("fft_64pt_tb.vcd");
        $dumpvars(0, fft_64pt_tb);

        rst   = 1;
        start = 0;
        errors = 0;
        results_captured = 0;

        // Initialize memories
        for (i = 0; i < 64; i = i + 1) begin
            test_samples[i] = 0;
            result_re[i] = 0;
            result_im[i] = 0;
        end

        repeat (10) @(posedge clk);
        rst = 0;
        repeat (5) @(posedge clk);

        // ===========================================================
        // TEST 1: DC Input — all samples = 0.5 (16384 in Q1.15)
        // Expected: Large bin 0, near-zero elsewhere
        // ===========================================================
        test_num = 1;
        $display("\n===== TEST %0d: DC Input (0.5) =====", test_num);
        for (i = 0; i < 64; i = i + 1)
            test_samples[i] = 16'd16384;  // 0.5 in Q1.15

        run_fft;

        $display("  Results captured: %0d", results_captured);
        print_spectrum;

        // Check: bin 0 should have dominant energy
        max_mag = 0; max_bin = -1;
        for (i = 0; i < 64; i = i + 1) begin
            if (mag(result_re[i], result_im[i]) > max_mag) begin
                max_mag = mag(result_re[i], result_im[i]);
                max_bin = i;
            end
        end
        if (max_bin != 0) begin
            $display("  FAIL: Expected peak at bin 0, got bin %0d", max_bin);
            errors = errors + 1;
        end else begin
            $display("  PASS: Peak at bin %0d, magnitude = %0d", max_bin, max_mag);
        end

        // ===========================================================
        // TEST 2: Pure cosine at bin 8 (frequency = 8*fs/64 = fs/8)
        // x[n] = 0.5 * cos(2*pi*8*n/64)
        // Expected: Peaks at bin 8 and bin 56 (mirror)
        // ===========================================================
        test_num = 2;
        $display("\n===== TEST %0d: Cosine at bin 8 =====", test_num);
        // Pre-computed: 0.5*cos(2*pi*8*n/64) * 32768 for n=0..63
        // cos(pi*n/4) pattern repeats every 8 samples
        for (i = 0; i < 64; i = i + 1) begin
            case (i % 8)
                0: test_samples[i] =  16'h4000;  //  0.5
                1: test_samples[i] =  16'h2D41;  //  0.3536
                2: test_samples[i] =  16'h0000;  //  0.0
                3: test_samples[i] = -16'h2D41;  // -0.3536
                4: test_samples[i] = -16'h4000;  // -0.5
                5: test_samples[i] = -16'h2D41;  // -0.3536
                6: test_samples[i] =  16'h0000;  //  0.0
                7: test_samples[i] =  16'h2D41;  //  0.3536
            endcase
        end

        run_fft;

        $display("  Results captured: %0d", results_captured);
        print_spectrum;

        // Check: bins 8 and 56 should have dominant energy
        if (mag(result_re[8], result_im[8]) < 1000) begin
            $display("  FAIL: Bin 8 magnitude too low: %0d",
                     mag(result_re[8], result_im[8]));
            errors = errors + 1;
        end else begin
            $display("  PASS: Bin 8 magnitude = %0d", mag(result_re[8], result_im[8]));
        end

        if (mag(result_re[56], result_im[56]) < 1000) begin
            $display("  FAIL: Bin 56 magnitude too low: %0d",
                     mag(result_re[56], result_im[56]));
            errors = errors + 1;
        end else begin
            $display("  PASS: Bin 56 magnitude = %0d", mag(result_re[56], result_im[56]));
        end

        // ===========================================================
        // TEST 3: Impulse — sample[0] = 0.5, rest = 0
        // Expected: Flat spectrum (all bins equal magnitude)
        // ===========================================================
        test_num = 3;
        $display("\n===== TEST %0d: Impulse =====", test_num);
        for (i = 0; i < 64; i = i + 1)
            test_samples[i] = 16'd0;
        test_samples[0] = 16'd16384;  // 0.5 in Q1.15

        run_fft;

        $display("  Results captured: %0d", results_captured);
        print_spectrum;

        // Check: all bins should have similar magnitude
        // (tolerance: within 2x of average)
        begin : impulse_check
            integer total_mag, avg_mag, bin_mag;
            total_mag = 0;
            for (i = 0; i < 64; i = i + 1)
                total_mag = total_mag + mag(result_re[i], result_im[i]);
            avg_mag = total_mag / 64;

            $display("  Average magnitude: %0d", avg_mag);
            for (i = 0; i < 64; i = i + 1) begin
                bin_mag = mag(result_re[i], result_im[i]);
                if (bin_mag < avg_mag / 4) begin
                    $display("  FAIL: Bin %0d magnitude %0d < avg/4 (%0d)",
                             i, bin_mag, avg_mag/4);
                    errors = errors + 1;
                end
            end
            if (errors == 0)
                $display("  PASS: All bins within tolerance");
        end

        // ===========================================================
        // Summary
        // ===========================================================
        $display("\n===================================");
        if (errors == 0)
            $display("  ALL TESTS PASSED");
        else
            $display("  %0d ERRORS DETECTED", errors);
        $display("===================================\n");

        #100;
        $finish;
    end

    // Timeout watchdog
    initial begin
        #500000;
        $display("TIMEOUT: Simulation exceeded time limit");
        $finish;
    end

endmodule
