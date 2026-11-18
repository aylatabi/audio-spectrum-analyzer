// fft_stream_mock.v
// Pretends to be the FFT IP's output stream (Xilinx xfft m_axis_data style).
// Streams the Python-made frames.mem one bin per beat, then idles.
// Used to test fft_stream_buffer in sim, and on the board (USE_MOCK = 1 in
// system_top) to prove the real-FFT path before the FFT is wired in.
//
//   m_axis_tdata = {Im[15:0], Re[15:0]}   (same packing as xfft)
//   m_axis_tuser = bin index              (like xfft XK_INDEX)
`timescale 1ns / 1ps

module fft_stream_mock #(
    parameter NFRAMES     = 24,
    parameter NBINS_LOG2  = 9,              // 512 beats per frame (frames.mem stride)
    parameter WAIT_CYCLES = 1000,           // idle cycles between frames
    parameter BITREV      = 0,              // 1: send bins in bit-reversed order (xfft default)
    parameter GAPS        = 0,              // 1: pseudo-random tvalid gaps inside a frame
    parameter MEM_FILE    = "frames.mem"
)(
    input  wire        clk,
    input  wire        rst,
    output wire [31:0] m_axis_tdata,
    output reg         m_axis_tvalid,
    output wire        m_axis_tlast,
    output wire [15:0] m_axis_tuser,
    input  wire        m_axis_tready
);
    localparam NBINS      = 1 << NBINS_LOG2;
    localparam FRAME_BITS = (NFRAMES > 1) ? $clog2(NFRAMES) : 1;

    reg [31:0] mem [0:NFRAMES * NBINS - 1];
    initial $readmemh(MEM_FILE, mem);

    reg [FRAME_BITS-1:0] frame_idx;
    reg [NBINS_LOG2-1:0] beat;
    reg [31:0]           wait_cnt;
    reg                  sending;
    reg [15:0]           lfsr;

    // bin index for this beat (optionally bit-reversed)
    reg [NBINS_LOG2-1:0] bin;
    integer k;
    always @(*) begin
        for (k = 0; k < NBINS_LOG2; k = k + 1)
            bin[k] = BITREV ? beat[NBINS_LOG2-1-k] : beat[k];
    end

    assign m_axis_tdata = mem[frame_idx * NBINS + bin];
    assign m_axis_tuser = {{(16-NBINS_LOG2){1'b0}}, bin};
    assign m_axis_tlast = m_axis_tvalid && (beat == NBINS - 1);

    wire gap_now = GAPS ? lfsr[0] & lfsr[3] : 1'b0;   // ~25% idle beats

    always @(posedge clk) begin
        if (rst) begin
            frame_idx     <= 0;
            beat          <= 0;
            wait_cnt      <= 0;
            sending       <= 0;
            m_axis_tvalid <= 0;
            lfsr          <= 16'hACE1;
        end else begin
            lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};

            if (!sending) begin
                if (wait_cnt >= WAIT_CYCLES) begin
                    wait_cnt      <= 0;
                    sending       <= 1;
                    beat          <= 0;
                    m_axis_tvalid <= !gap_now;
                end else
                    wait_cnt <= wait_cnt + 1;
            end else begin
                if (m_axis_tvalid && m_axis_tready) begin
                    if (beat == NBINS - 1) begin
                        sending       <= 0;
                        m_axis_tvalid <= 0;
                        frame_idx     <= (frame_idx == NFRAMES - 1) ? 0 : frame_idx + 1;
                    end else begin
                        beat          <= beat + 1;
                        m_axis_tvalid <= !gap_now;
                    end
                end else
                    m_axis_tvalid <= !gap_now || m_axis_tvalid;  // once valid, hold until taken
            end
        end
    end
endmodule
