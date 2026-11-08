// tb_spectrum_processor.v
// mock buffer -> spectrum_processor, checks all 32 bars + peak bin against Python.
`timescale 1ns / 1ps

module tb_spectrum_processor;
    localparam NFRAMES = 24;

    reg clk = 0, rst = 1;
    always #5 clk = ~clk;

    wire [10:0] rd_addr;
    wire signed [15:0] rd_re, rd_im;
    wire frame_ready, frame_ack, frame_done;
    reg  [4:0]  bar_rd_idx = 0;
    wire [7:0]  bar_rd_height;
    wire [10:0] peak_bin;

    fft_buffer_mock #(.NFRAMES(NFRAMES), .WAIT_CYCLES(100), .MEM_FILE("frames.mem")) mock (
        .clk(clk), .rst(rst), .rd_addr(rd_addr), .rd_re(rd_re), .rd_im(rd_im),
        .frame_ready(frame_ready), .frame_ack(frame_ack));

    spectrum_processor dut (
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

    integer f, j, bad, fails = 0;
    initial begin
        repeat (3) @(posedge clk);
        #1 rst = 0;

        for (f = 0; f < NFRAMES; f = f + 1) begin
            @(posedge frame_done); #1;
            bad = 0;
            for (j = 0; j < 32; j = j + 1) begin
                bar_rd_idx = j; #1;
                if (bar_rd_height !== exp_bars[f*32 + j]) begin
                    if (bad < 5)
                        $display("  frame %0d bar %0d: got %0d, expected %0d",
                                 f, j, bar_rd_height, exp_bars[f*32 + j]);
                    bad = bad + 1;
                end
            end
            if (peak_bin !== exp_peaks[f]) bad = bad + 1;

            if (bad == 0) $display("Frame %0d: 32 bars + peak bin %0d  PASS", f, peak_bin);
            else begin
                $display("Frame %0d: %0d mismatches  FAIL", f, bad);
                fails = fails + 1;
            end
        end

        if (fails == 0) $display("ALL PASS"); else $display("SOME FAILED");
        $finish;
    end
endmodule
