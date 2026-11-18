// Sam 16-bit signed PCM -> double buffer -> XFFT AXI4-S -> existing UART v1.
// Uses external XFFT core ports: core is instantiated by zybo_live_top.
// Clock: 100MHz PL. Input pcm_valid is a one-cycle pulse on this clock.
// FFT config: 512 point / fixed-point scaled radix-2 / natural order.
// Nine stages with right shift 1 each: SCALE_SCH=18'h15555 -> 1/512.
// For NFFT fixed and no cyclic prefix: FWD_INV at bit0, SCALE_SCH bits[18:1].
// Config TDATA = 24'h02AAAB. Check generated XFFT port widths in Vivado.
module fft_live_pipeline #(
    parameter integer CLOCK_HZ=100_000_000,
    parameter integer BAUD=2_000_000
)(
    input wire clk, input wire reset,
    input wire pcm_valid, input wire [15:0] pcm_sample,
    output wire [23:0] cfg_tdata, output wire cfg_tvalid,
    input wire cfg_tready,
    output wire [31:0] s_tdata, output wire s_tvalid, output wire s_tlast,
    input wire s_tready,
    input wire [31:0] m_tdata, input wire m_tvalid, input wire m_tlast,
    output wire m_tready,
    output wire uart_txd,
    output wire [15:0] uart_frames_sent, uart_frames_dropped,
    output wire uart_transmitting,
    output wire [31:0] pcm_frames_complete, pcm_frames_dropped, pcm_frames_to_fft
);
    reg configured;
    assign cfg_tdata = 24'h02AAAB;
    assign cfg_tvalid = !configured;
    always @(posedge clk) begin
        if (reset) configured<=0;
        else if (cfg_tvalid && cfg_tready) configured<=1;
    end
    // Do not start FFT samples until configuration accepted.
    wire buf_valid, buf_last;
    wire [31:0] buf_data;
    assign s_tvalid = buf_valid && configured;
    assign s_tdata = buf_data;
    assign s_tlast = buf_last && configured;
    pcm_frame_buffer frame_buf (
        .clk(clk), .reset(reset), .pcm_valid(pcm_valid),
        .pcm_sample(pcm_sample), .fft_tvalid(buf_valid),
        .fft_tdata(buf_data), .fft_tlast(buf_last),
        .fft_tready(s_tready && configured),
        .complete_frames(pcm_frames_complete),
        .dropped_frames(pcm_frames_dropped),
        .output_frames(pcm_frames_to_fft)
    );
    // AXI TVALID must not assert before FFT config has been received.
    // We gate the handshake with configured; the data is held by the buffer.
    // m_tready stays high: FFT result continuously consumed and either sent
    // or dropped as whole frames by the UART bridge when bandwidth is exhausted.
    fft_uart_bridge #(.CLOCK_HZ(CLOCK_HZ), .BAUD(BAUD)) bridge (
        .clk(clk), .reset(reset),
        .fft_tvalid(m_tvalid), .fft_tdata(m_tdata), .fft_tlast(m_tlast),
        .fft_tready(m_tready), .uart_txd(uart_txd),
        .frames_sent(uart_frames_sent), .frames_dropped(uart_frames_dropped),
        .transmitting(uart_transmitting)
    );
endmodule
