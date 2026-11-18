// system_top.v -- Nexys A7 top for the full audio -> FFT -> VGA system.
//
//   USE_MOCK = 1 : fft_stream_mock replays frames.mem as an FFT output stream.
//                  Exercises the exact real-FFT path (stream buffer and onward)
//                  so it can be verified on the board before the FFT is wired in.
//   USE_MOCK = 0 : Fritz's audio + FFT drives the stream (see the slot below).
//
// The older board_test/vga_top.v (fft_buffer_mock, no stream buffer) is kept
// unchanged as the known-good backup demo.
//
// LEDs: LD0 = heartbeat (blinks ~1.5 Hz while FFT frames are processed)
//       LD1 = frame length error (a frame did not have 512 bins)
//       LD2 = frame dropped (should stay off)
`timescale 1ns / 1ps

module system_top #(
    parameter USE_MOCK = 1,
    parameter USE_INDEX = 0             // set 1 if the FFT outputs bit-reversed order + XK_INDEX on tuser
)(
    input  wire       clk_100mhz,
    output wire       vga_hs,
    output wire       vga_vs,
    output wire [3:0] vga_r,
    output wire [3:0] vga_g,
    output wire [3:0] vga_b,
    output wire [2:0] led
);

    wire pix_clk, pll_locked;
    wire reset = ~pll_locked;

    pll_25mhz u_pll (
        .clk_100mhz (clk_100mhz),
        .clk_25mhz  (pix_clk),
        .locked     (pll_locked)
    );

    // ------------------------------------------------------------
    // FFT output stream (100 MHz domain)
    // ------------------------------------------------------------
    wire [31:0] fft_tdata;      // [15:0] = Re, [31:16] = Im, both signed 16-bit
    wire        fft_tvalid;
    wire        fft_tlast;      // last bin of a 512-bin frame
    wire [15:0] fft_tuser;      // bin index (only needed if USE_INDEX = 1)
    wire        fft_tready;     // always 1 from the buffer

    generate
        if (USE_MOCK) begin : g_mock
            fft_stream_mock #(
                .NFRAMES     (24),
                .WAIT_CYCLES (15_000_000),   // ~0.15 s per frame (demo pace)
                .BITREV      (USE_INDEX),
                .MEM_FILE    ("frames.mem")
            ) u_src (
                .clk           (clk_100mhz),
                .rst           (reset),
                .m_axis_tdata  (fft_tdata),
                .m_axis_tvalid (fft_tvalid),
                .m_axis_tlast  (fft_tlast),
                .m_axis_tuser  (fft_tuser),
                .m_axis_tready (fft_tready)
            );
        end else begin : g_fft
            // ====================================================
            // FRITZ: instantiate the audio + FFT chain here.
            // Requirements for the output side:
            //   * clocked by clk_100mhz (or add a CDC FIFO before this point)
            //   * 512-point FFT, 16-bit scaled output
            //   * tdata = {Im[15:0], Re[15:0]}  (xfft default packing)
            //   * tlast on the last bin of every frame
            //   * natural output order, OR set USE_INDEX = 1 and drive tuser
            //     with XK_INDEX
            //
            // Example (rename to match the real module):
            //
            //   audio_fft u_audio_fft (
            //       .clk               (clk_100mhz),
            //       .rst               (reset),
            //       ...mic pins...
            //       .m_axis_data_tdata (fft_tdata),
            //       .m_axis_data_tvalid(fft_tvalid),
            //       .m_axis_data_tlast (fft_tlast),
            //       .m_axis_data_tuser (fft_tuser),
            //       .m_axis_data_tready(fft_tready)
            //   );
            // ====================================================
            assign fft_tdata  = 32'd0;
            assign fft_tvalid = 1'b0;
            assign fft_tlast  = 1'b0;
            assign fft_tuser  = 16'd0;
        end
    endgenerate

    // ------------------------------------------------------------
    // Spectrum + VGA
    // ------------------------------------------------------------
    wire [10:0] peak_bin;

    spectrum_display #(
        .USE_INDEX (USE_INDEX)
    ) u_disp (
        .dsp_clk         (clk_100mhz),
        .dsp_rst         (reset),
        .s_axis_tdata    (fft_tdata),
        .s_axis_tvalid   (fft_tvalid),
        .s_axis_tlast    (fft_tlast),
        .s_axis_tuser    (fft_tuser),
        .s_axis_tready   (fft_tready),
        .pix_clk         (pix_clk),
        .pix_rst         (reset),
        .vga_hs          (vga_hs),
        .vga_vs          (vga_vs),
        .vga_r           (vga_r),
        .vga_g           (vga_g),
        .vga_b           (vga_b),
        .frame_heartbeat (led[0]),
        .len_err         (led[1]),
        .dropped_seen    (led[2]),
        .peak_bin        (peak_bin)
    );

endmodule
