// mic_pcm_source.v
// Sam's microphone chain wired end to end:
//   PDM mic (2.4 MHz) -> 3rd-order CIC, decimate by 50 (clk_mic domain)
//   -> async FIFO -> 151-tap FIR (100 MHz) -> scale to 16-bit signed PCM.
// Output: pcm_valid is a one-cycle pulse on clk_100mhz, 48,000 times a second.
//
// Sam's modules use an active-low reset; this wrapper takes active-high.
// The chain is held in reset for ~1.3 ms after `reset` drops so the mic
// clock (clk_wiz_0 -> 24 MHz -> /10) is running before the FIFO leaves reset.
`timescale 1ns / 1ps

module mic_pcm_source #(
    parameter MIC_LRSEL = 1'b0          // flip to 1 if the bars show only noise
)(
    input  wire        clk_100mhz,
    input  wire        reset,           // active high, 100 MHz domain
    // Nexys A7 onboard PDM microphone
    output wire        m_clk,
    input  wire        m_data,
    output wire        m_lrsel,
    // PCM out (100 MHz domain)
    output wire        pcm_valid,
    output wire [15:0] pcm_sample,
    // status
    output wire        fifo_overflow
);
    assign m_lrsel = MIC_LRSEL;

    // ---- hold Sam's chain in reset until the mic clock is up ----
    reg [16:0] rst_cnt;
    reg        chain_rst_n;
    always @(posedge clk_100mhz) begin
        if (reset) begin
            rst_cnt     <= 0;
            chain_rst_n <= 1'b0;
        end else if (!chain_rst_n) begin
            rst_cnt <= rst_cnt + 1'b1;
            if (&rst_cnt) chain_rst_n <= 1'b1;
        end
    end

    // ---- PDM capture (clk_mic = 2.4 MHz) ----
    wire clk_mic, pdm_bit;
    pdm_mic_interface u_pdm (
        .clk_global (clk_100mhz),
        .mic_data   (m_data),
        .pdm_bit    (pdm_bit),
        .clk_mic    (clk_mic)
    );
    assign m_clk = clk_mic;

    // ---- CIC: 2.4 MHz -> 48 kHz ----
    wire signed [17:0] cic_out;
    wire               cic_valid;
    cic u_cic (
        .pdm_bit   (pdm_bit),
        .clk_mic   (clk_mic),
        .reset     (chain_rst_n),
        .cic_out   (cic_out),
        .cic_valid (cic_valid)
    );

    // ---- clk_mic -> 100 MHz ----
    wire signed [17:0] fifo_out;
    wire fifo_full, fifo_empty, fifo_underflow, fir_rd_en;
    cic_fir_fifo u_fifo (
        .clk_mic    (clk_mic),
        .clk_100MHz (clk_100mhz),
        .reset      (chain_rst_n),
        .cic_out    (cic_out),
        .cic_valid  (cic_valid),
        .rd_en      (fir_rd_en),
        .sample_out (fifo_out),
        .full       (fifo_full),
        .empty      (fifo_empty),
        .overflow   (fifo_overflow),
        .underflow  (fifo_underflow)
    );

    // ---- FIR low-pass (100 MHz) ----
    wire signed [41:0] fir_out;
    wire               fir_out_valid;
    fir u_fir (
        .clk           (clk_100mhz),
        .reset         (chain_rst_n),
        .empty         (fifo_empty),
        .sample_in     (fifo_out),
        .fir_out       (fir_out),
        .fir_out_valid (fir_out_valid),
        .rd_en         (fir_rd_en)
    );

    // ---- 42-bit -> 16-bit signed PCM ----
    scaling u_scale (
        .fir_out_valid (fir_out_valid),
        .fir_out       (fir_out),
        .fft_sample    (pcm_sample),
        .fft_ready     (pcm_valid)
    );

endmodule
