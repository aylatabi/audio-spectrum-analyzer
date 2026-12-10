// tb_mic_pcm_source.v
// Fake PDM microphone (2nd-order sigma-delta of a sine) -> mic_pcm_source
// (Sam's PDM capture, CIC, FIFO, FIR, scaling). Writes every PCM sample to
// mic_pcm_out.txt; sim/check_mic_pcm.py checks the rate and the tone bin.
//
// Needs sim/stubs/ip_stubs.v (behavioral clk_wiz_0 + fifo_generator_0).
// Run from rtl/ so fir_coefficients.mem is found.
`timescale 1ns / 1ps

module tb_mic_pcm_source;
    parameter real TONE_HZ  = 937.5;
    parameter real AMPL     = 0.5;      // fraction of full PDM scale
    parameter integer NSAMP = 900;      // PCM samples to record

    reg clk = 0, reset = 1;
    always #5 clk = ~clk;               // 100 MHz

    wire m_clk, m_lrsel, pcm_valid, overflow;
    wire [15:0] pcm_sample;
    reg  m_data = 0;

    mic_pcm_source dut (
        .clk_100mhz(clk), .reset(reset),
        .m_clk(m_clk), .m_data(m_data), .m_lrsel(m_lrsel),
        .pcm_valid(pcm_valid), .pcm_sample(pcm_sample),
        .fifo_overflow(overflow));

    // 2nd-order sigma-delta modulator, new bit after each falling mic clock
    real t = 0.0, x, i1 = 0.0, i2 = 0.0, fb;
    always @(negedge m_clk) begin
        t  = $realtime * 1.0e-9;
        x  = AMPL * $sin(6.283185307179586 * TONE_HZ * t);
        fb = m_data ? 1.0 : -1.0;
        i1 = i1 + x - fb;
        i2 = i2 + i1 - fb;
        m_data <= (i2 >= 0.0);
    end

    integer fd, n = 0, ovf = 0;
    always @(posedge clk) begin
        if (pcm_valid) begin
            $fdisplay(fd, "%0d %0d", $time, $signed(pcm_sample));
            n = n + 1;
            if (n == NSAMP) begin
                $display("recorded %0d PCM samples, fifo overflows=%0d", n, ovf);
                $fclose(fd);
                $finish;
            end
        end
        if (overflow) ovf = ovf + 1;
    end

    initial begin
        fd = $fopen("mic_pcm_out.txt", "w");
        repeat (20) @(posedge clk);
        reset = 0;
        #40_000_000;
        $display("TIMEOUT after %0d samples  FAIL", n);
        $finish;
    end
endmodule
