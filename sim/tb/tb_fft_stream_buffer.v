// tb_fft_stream_buffer.v
// FFT-style stream (fft_stream_mock) -> fft_stream_buffer -> spectrum_processor.
// Checks all 32 bars + peak bin of every frame against Python (same expected
// files as tb_spectrum_processor), plus no dropped frames / length errors.
//
// Override for the variants:
//   -P tb_fft_stream_buffer.WAIT=0        back-to-back frames
//   -P tb_fft_stream_buffer.GAPS=1        random tvalid gaps
//   -P tb_fft_stream_buffer.BITREV=1      bit-reversed order, addressed by tuser
`timescale 1ns / 1ps

module tb_fft_stream_buffer;
    parameter NFRAMES = 24;
    parameter WAIT    = 50;
    parameter GAPS    = 0;
    parameter BITREV  = 0;

    reg clk = 0, rst = 1;
    always #5 clk = ~clk;

    wire [31:0] tdata;
    wire [15:0] tuser;
    wire        tvalid, tlast, tready;

    wire [10:0] rd_addr;
    wire signed [15:0] rd_re, rd_im;
    wire frame_ready, frame_ack, frame_done, frame_dropped, len_err;
    reg  [4:0]  bar_rd_idx = 0;
    wire [7:0]  bar_rd_height;
    wire [10:0] peak_bin;

    fft_stream_mock #(.NFRAMES(NFRAMES), .WAIT_CYCLES(WAIT), .BITREV(BITREV),
                      .GAPS(GAPS), .MEM_FILE("frames.mem")) src (
        .clk(clk), .rst(rst),
        .m_axis_tdata(tdata), .m_axis_tvalid(tvalid), .m_axis_tlast(tlast),
        .m_axis_tuser(tuser), .m_axis_tready(tready));

    fft_stream_buffer #(.NBINS_LOG2(9), .USE_INDEX(BITREV)) dut (
        .clk(clk), .rst(rst),
        .s_axis_tdata(tdata), .s_axis_tvalid(tvalid), .s_axis_tlast(tlast),
        .s_axis_tuser(tuser), .s_axis_tready(tready),
        .rd_addr(rd_addr), .rd_re(rd_re), .rd_im(rd_im),
        .frame_ready(frame_ready), .frame_ack(frame_ack),
        .frame_dropped(frame_dropped), .len_err(len_err));

    spectrum_processor sp (
        .clk(clk), .rst(rst),
        .frame_ready(frame_ready), .frame_ack(frame_ack),
        .rd_addr(rd_addr), .rd_re(rd_re), .rd_im(rd_im),
        .bar_rd_idx(bar_rd_idx), .bar_rd_height(bar_rd_height),
        .peak_bin(peak_bin), .frame_done(frame_done));

    reg [7:0]  exp_bars  [0:NFRAMES*32-1];
    reg [10:0] exp_peaks [0:NFRAMES-1];
    initial begin
        $readmemh("expected_bars.mem",  exp_bars);
        $readmemh("expected_peaks.mem", exp_peaks);
    end

    integer drops = 0;
    always @(posedge clk) if (frame_dropped) drops = drops + 1;

    integer f, j, bad, fails = 0;
    initial begin
        $display("tb_fft_stream_buffer: WAIT=%0d GAPS=%0d BITREV=%0d", WAIT, GAPS, BITREV);
        repeat (3) @(posedge clk);
        #1 rst = 0;

        // two passes through the frame set: second pass checks bank wrap/reuse
        for (f = 0; f < 2*NFRAMES; f = f + 1) begin
            @(posedge frame_done); #1;
            bad = 0;
            for (j = 0; j < 32; j = j + 1) begin
                bar_rd_idx = j; #1;
                if (bar_rd_height !== exp_bars[(f % NFRAMES)*32 + j]) begin
                    if (bad < 5)
                        $display("  frame %0d bar %0d: got %0d, expected %0d",
                                 f, j, bar_rd_height, exp_bars[(f % NFRAMES)*32 + j]);
                    bad = bad + 1;
                end
            end
            if (peak_bin !== exp_peaks[f % NFRAMES]) begin
                $display("  frame %0d peak: got %0d, expected %0d", f, peak_bin, exp_peaks[f % NFRAMES]);
                bad = bad + 1;
            end
            if (bad != 0) begin
                $display("Frame %0d: %0d mismatches  FAIL", f, bad);
                fails = fails + 1;
            end
        end

        if (drops != 0) begin $display("dropped frames: %0d  FAIL", drops); fails = fails + 1; end
        if (len_err)    begin $display("len_err set  FAIL");                fails = fails + 1; end

        if (fails == 0) $display("ALL PASS (%0d frames)", 2*NFRAMES);
        else            $display("SOME FAILED");
        $finish;
    end

    initial begin
        #50_000_000;
        $display("TIMEOUT  FAIL");
        $finish;
    end
endmodule
