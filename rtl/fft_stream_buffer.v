// fft_stream_buffer.v
// Bridge: FFT AXI-Stream output (Xilinx xfft or similar) -> the BRAM-style
// read port + frame_ready/frame_ack handshake that spectrum_processor expects.
// Drop-in replacement for sim/mocks/fft_buffer_mock.v.
//
//   s_axis_tdata[15:0]  = Re  (signed 16-bit)   <- same packing as xfft m_axis_data
//   s_axis_tdata[31:16] = Im  (signed 16-bit)
//   s_axis_tlast        = last bin of the frame
//   s_axis_tuser[8:0]   = bin index (xfft XK_INDEX), only used if USE_INDEX = 1
//
// Two banks (ping-pong): the FFT writes one bank while spectrum_processor
// reads the other, so a new frame can stream in during processing.
// If a frame finishes while the other bank is still unread, that new frame
// is dropped (frame_dropped pulses). At 48 kHz / 512 pts a frame takes
// ~10.7 ms and processing ~260 cycles, so this should never happen.
//
// Clock: same clock as spectrum_processor (100 MHz on the Nexys A7).
// The FFT's m_axis output must be in that clock domain.
`timescale 1ns / 1ps

module fft_stream_buffer #(
    parameter NBINS_LOG2 = 9,               // 512-pt FFT
    parameter USE_INDEX  = 0                // 1: write address = s_axis_tuser (bit-reversed output OK)
                                            // 0: write address = beat counter (needs natural order)
)(
    input  wire        clk,
    input  wire        rst,

    // FFT output stream
    input  wire [31:0] s_axis_tdata,
    input  wire        s_axis_tvalid,
    input  wire        s_axis_tlast,
    input  wire [15:0] s_axis_tuser,
    output wire        s_axis_tready,

    // read side (same as fft_buffer_mock)
    input  wire [10:0] rd_addr,
    output reg  signed [15:0] rd_re,
    output reg  signed [15:0] rd_im,
    output reg         frame_ready,
    input  wire        frame_ack,

    // debug / status
    output reg         frame_dropped,       // 1-cycle pulse: a full frame was discarded
    output reg         len_err              // sticky: a frame had != 2^NBINS_LOG2 beats
);
    localparam NBINS = 1 << NBINS_LOG2;
    localparam AW    = NBINS_LOG2;

    assign s_axis_tready = 1'b1;            // always accept; never stall the FFT

    // ------------------------------------------------------------
    // Two banks x NBINS words (infers simple dual-port BRAM)
    // ------------------------------------------------------------
    reg [31:0] mem [0:2*NBINS-1];

    reg          wbank;                     // bank the FFT is writing
    reg          rbank;                     // bank being offered / read
    reg [AW-1:0] beat_cnt;                  // beats received this frame
    reg          pending;                   // bank ~wbank holds a complete, unreleased frame

    wire          beat   = s_axis_tvalid & s_axis_tready;
    wire [AW-1:0] w_idx  = USE_INDEX ? s_axis_tuser[AW-1:0] : beat_cnt;

    always @(posedge clk)
        if (beat) mem[{wbank, w_idx}] <= s_axis_tdata;

    // ------------------------------------------------------------
    // Read port: 1-cycle latency, like real BRAM / the mock
    // ------------------------------------------------------------
    reg [31:0] word;
    always @(posedge clk)
        word <= mem[{rbank, rd_addr[AW-1:0]}];

    always @(*) begin
        rd_re = word[15:0];
        rd_im = word[31:16];
    end

    // ------------------------------------------------------------
    // Control
    // ------------------------------------------------------------
    localparam R_IDLE = 2'd0, R_READY = 2'd1, R_GAP = 2'd2;
    reg [1:0] rstate;

    wire frame_end = beat & s_axis_tlast;
    wire release_now = (rstate == R_READY) & frame_ack;
    wire bank_free   = ~pending | release_now;

    always @(posedge clk) begin
        if (rst) begin
            wbank         <= 1'b0;
            rbank         <= 1'b1;
            beat_cnt      <= 0;
            pending       <= 1'b0;
            rstate        <= R_IDLE;
            frame_ready   <= 1'b0;
            frame_dropped <= 1'b0;
            len_err       <= 1'b0;
        end else begin
            frame_dropped <= 1'b0;

            // ---- write side ----
            if (beat) beat_cnt <= frame_end ? {AW{1'b0}} : beat_cnt + 1'b1;

            if (frame_end && beat_cnt != NBINS - 1)
                len_err <= 1'b1;

            if (frame_end) begin
                if (bank_free) begin
                    wbank   <= ~wbank;          // hand this bank to the reader
                    pending <= 1'b1;
                end else begin
                    frame_dropped <= 1'b1;      // reader busy: overwrite this bank next frame
                end
            end else if (release_now) begin
                pending <= 1'b0;
            end

            // ---- read side (handshake identical to fft_buffer_mock) ----
            case (rstate)
                R_IDLE: if (pending) begin
                    rbank       <= ~wbank;
                    frame_ready <= 1'b1;
                    rstate      <= R_READY;
                end
                R_READY: if (frame_ack) begin
                    frame_ready <= 1'b0;
                    rstate      <= R_GAP;       // keep ready low >= 1 cycle
                end
                R_GAP: rstate <= R_IDLE;
                default: rstate <= R_IDLE;
            endcase
        end
    end

endmodule
