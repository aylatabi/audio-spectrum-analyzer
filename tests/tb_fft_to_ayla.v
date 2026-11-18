`timescale 1ns / 1ps
// Functional rehearsal: fabricated XFFT bins -> REAL frame buffer -> REAL Ayla
// spectrum_processor. This does not simulate the full XFFT IP.
module tb_fft_to_ayla;
    reg clk=0, rst=1;
    always #5 clk=~clk;
    reg fft_valid=0, fft_last=0;
    reg [31:0] fft_data=0;
    wire frame_ready, frame_ack, frame_done;
    wire [10:0] rd_addr, peak_bin;
    wire signed [15:0] rd_re, rd_im;
    reg [4:0] bar_idx=0;
    wire [7:0] bar_height;
    wire [31:0] good, dropped;
    fft_vga_frame_buffer u_buf (
        .clk(clk), .rst(rst),
        .fft_tvalid(fft_valid), .fft_tdata(fft_data),
        .fft_tlast(fft_last), .fft_tready(1'b1),
        .frame_ready(frame_ready), .frame_ack(frame_ack),
        .rd_addr(rd_addr), .rd_re(rd_re), .rd_im(rd_im),
        .accepted_frames(good), .dropped_frames(dropped)
    );
    spectrum_processor u_ayla (
        .clk(clk), .rst(rst),
        .frame_ready(frame_ready), .frame_ack(frame_ack),
        .rd_addr(rd_addr), .rd_re(rd_re), .rd_im(rd_im),
        .bar_rd_idx(bar_idx), .bar_rd_height(bar_height),
        .peak_bin(peak_bin), .frame_done(frame_done)
    );
    integer k;
    initial begin
        repeat(10) @(negedge clk);
        rst=0;
        for (k=0;k<512;k=k+1) begin
            @(negedge clk);
            fft_valid=1;
            fft_data=(k==10)? 32'hE0000000 : 32'h00000000;
            fft_last=(k==511);
        end
        @(negedge clk); fft_valid=0; fft_last=0;
        wait(frame_done);
        @(negedge clk); bar_idx=5'd1;
        #1;
        if (peak_bin !== 11'd10) $fatal(1,"FAIL peak bin: got %0d",peak_bin);
        if (bar_height == 0) $fatal(1,"FAIL bar 1 was zero");
        if (good != 1 || dropped != 0) $fatal(1,"FAIL counters good=%0d dropped=%0d",good,dropped);
        $display("TEST_PASS FFT->Ayla VGA buffer: peak bin 10, bar 1=%0d, accepted=1, dropped=0",bar_height);
        $finish;
    end
    initial begin
        #150000;
        $fatal(1,"TIMEOUT no frame_done");
    end
endmodule
