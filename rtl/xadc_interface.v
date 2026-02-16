//============================================================================
// xadc_interface.v — XADC DRP Interface for Artix-7
//============================================================================
// Continuously samples VAUX6 (channel 0x16) using the DRP (Dynamic
// Reconfiguration Port) interface. Output is 12-bit ADC data left-justified
// into 16-bit Q1.15 format for direct FFT input.
//
// The XADC is instantiated as a hard primitive (XADC #(...)).
// Sampling rate is determined by the XADC internal sequencer.
//============================================================================

module xadc_interface (
    input  wire        clk,          // 100 MHz system clock
    input  wire        rst,
    // Analog input pins
    input  wire        vauxp6,       // VAUX6 positive
    input  wire        vauxn6,       // VAUX6 negative
    // Digital output
    output reg  [15:0] sample,       // 12-bit ADC data in Q1.15 format
    output reg         valid         // Pulse when new sample is ready
);

    // ---------------------------------------------------------------
    // XADC DRP signals
    // ---------------------------------------------------------------
    wire [15:0] do_out;       // DRP data output
    wire        drdy;         // DRP data ready
    wire        eoc;          // End of conversion
    wire        eos;          // End of sequence
    wire        busy;
    wire [4:0]  channel;      // Current channel being converted
    wire        alarm_unused;

    reg  [6:0]  daddr;        // DRP address
    reg         den;          // DRP enable
    reg         dwe;          // DRP write enable (always 0 for reads)

    // ---------------------------------------------------------------
    // XADC Primitive Instantiation
    // ---------------------------------------------------------------
    // Configuration:
    //   - Single channel mode, continuous sampling on VAUX6
    //   - DCLK = 100 MHz / 4 = 25 MHz ADCCLK (within spec)
    //   - Unipolar mode (0V to 1V input range)
    // ---------------------------------------------------------------
    XADC #(
        .INIT_40(16'h0003),    // Config reg 0: averaging off, bipolar
        .INIT_41(16'h2100),    // Config reg 1: continuous seq, ADCCLK/4
        .INIT_42(16'h0400),    // Config reg 2: ADCCLK = DCLK/4
        .INIT_48(16'h0040),    // Sequencer: enable VAUX6
        .INIT_49(16'h0000),    // Sequencer: channels (none extra)
        .INIT_4A(16'h0000),    // Averaging: none
        .INIT_4B(16'h0000),    // Averaging: none
        .INIT_4C(16'h0000),    // Bipolar: VAUX6 unipolar
        .INIT_4D(16'h0000),    // Bipolar: none
        .INIT_4E(16'h0000),    // Acquisition time: default
        .INIT_4F(16'h0000),    // Acquisition time: default
        .SIM_MONITOR_FILE(""),
        .SIM_DEVICE("7SERIES")
    ) u_xadc (
        // Clock & reset
        .DCLK     (clk),
        .RESET    (rst),
        // DRP interface
        .DADDR    (daddr),
        .DEN      (den),
        .DWE      (dwe),
        .DI       (16'h0000),
        .DO       (do_out),
        .DRDY     (drdy),
        // Status
        .EOC      (eoc),
        .EOS      (eos),
        .BUSY     (busy),
        .CHANNEL  (channel),
        .ALM      (alarm_unused),
        .OT       (),
        .MUXADDR  (),
        .JTAGBUSY (),
        .JTAGLOCKED (),
        .JTAGMODIFIED (),
        // Analog inputs
        .VP       (1'b0),       // VP/VN not used
        .VN       (1'b0),
        .VAUXP    ({10'b0, vauxp6, 5'b0}),  // VAUX[6] = bit 6
        .VAUXN    ({10'b0, vauxn6, 5'b0}),
        // Unused dedicated analog
        .CONVST   (1'b0),
        .CONVSTCLK (1'b0)
    );

    // ---------------------------------------------------------------
    // DRP Read FSM — reads conversion result after each EOC
    // ---------------------------------------------------------------
    localparam DRP_IDLE = 2'd0;
    localparam DRP_READ = 2'd1;
    localparam DRP_WAIT = 2'd2;

    reg [1:0] drp_state;

    always @(posedge clk) begin
        if (rst) begin
            drp_state <= DRP_IDLE;
            den       <= 0;
            dwe       <= 0;
            daddr     <= 0;
            sample    <= 0;
            valid     <= 0;
        end else begin
            den   <= 0;
            valid <= 0;

            case (drp_state)
                DRP_IDLE: begin
                    if (eoc) begin
                        // Read the status register to get channel, or
                        // directly read VAUX6 result register (addr 0x16)
                        daddr     <= 7'h16;  // VAUX6 result register
                        den       <= 1;
                        drp_state <= DRP_WAIT;
                    end
                end

                DRP_WAIT: begin
                    if (drdy) begin
                        // XADC result: 12 MSBs are ADC data [15:4]
                        // Convert to Q1.15: shift left by 3 for sign extension
                        // Result is unsigned 0..4095 → map to signed Q1.15
                        // Subtract midpoint (2048) to center around zero
                        sample    <= {do_out[15:4], 4'b0} - 16'h8000;
                        valid     <= 1;
                        drp_state <= DRP_IDLE;
                    end
                end

                default: drp_state <= DRP_IDLE;
            endcase
        end
    end

endmodule
