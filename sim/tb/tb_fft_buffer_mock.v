// tb_fft_buffer_mock.v
// Checks the mock on its own: acts like a simple consumer that reads all
// 1,025 bins, finds the peak, compares to Python's answer, then acks.
`timescale 1ns / 1ps

module tb_fft_buffer_mock;
    localparam NFRAMES = 3;
    localparam NBINS   = 1025;

    reg clk = 0, rst = 1;
    always #5 clk = ~clk;                       // 100 MHz

    reg  [10:0] rd_addr = 0;
    wire signed [15:0] rd_re, rd_im;
    wire frame_ready;
    reg  frame_ack = 0;

    fft_buffer_mock #(.NFRAMES(NFRAMES), .WAIT_CYCLES(100)) dut (
        .clk(clk), .rst(rst),
        .rd_addr(rd_addr), .rd_re(rd_re), .rd_im(rd_im),
        .frame_ready(frame_ready), .frame_ack(frame_ack)
    );

    reg [10:0] expected [0:NFRAMES-1];
    initial $readmemh("expected_peaks.mem", expected);

    integer f, k, fails = 0;
    reg [31:0] power, best;
    reg [10:0] best_bin;

    initial begin
        repeat (3) @(posedge clk);
        #1 rst = 0;

        for (f = 0; f < NFRAMES; f = f + 1) begin
            wait (frame_ready);
            @(posedge clk);
            best = 0; best_bin = 0;

            // put address k on rd_addr; after the next clock edge, bin k's data is out
            for (k = 0; k < NBINS; k = k + 1) begin
                rd_addr = k;
                @(posedge clk); #1;
                power = rd_re * rd_re + rd_im * rd_im;
                if (power > best) begin best = power; best_bin = k; end
            end

            if (best_bin == expected[f])
                $display("Frame %0d: peak bin %0d  PASS", f, best_bin);
            else begin
                $display("Frame %0d: peak bin %0d, expected %0d  FAIL", f, best_bin, expected[f]);
                fails = fails + 1;
            end

            frame_ack = 1; @(posedge clk); #1; frame_ack = 0;   // 1-cycle ack pulse
            wait (!frame_ready);                                // mock has dropped it
        end

        wait (frame_ready);                      // should wrap back to frame 0
        $display("Wrapped back to frame %0d", dut.frame_idx);
        if (fails == 0) $display("ALL PASS"); else $display("SOME FAILED");
        $finish;
    end
endmodule
