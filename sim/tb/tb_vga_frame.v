// tb_vga_frame.v -- render one 640x480 frame of vga_bars to vga_frame.txt
// (one "RGB" hex triple per pixel, row-major). Convert with:
//   python sim/render_frame.py vga_frame.txt vga_frame.png
// +TONE=1 shows the test-tone label instead of LIVE MIC.
`timescale 1ns / 1ps

module tb_vga_frame;
    reg clk = 0;
    always #20 clk = ~clk;

    reg  [9:0] px = 0, py = 0;
    reg        tone = 0;
    reg [255:0] heights;
    wire [3:0] r, g, b;

    vga_bars dut (
        .pix_clk(clk), .reset(1'b0), .video_active(1'b1),
        .pixel_x(px), .pixel_y(py), .tone_mode(tone),
        .band_heights(heights), .vga_r(r), .vga_g(g), .vga_b(b));

    // a plausible spectrum: bump at bar 1, falling slope, a few peaks
    integer j, fd, x, y, t;
    initial begin
        if ($value$plusargs("TONE=%d", t)) tone = t;
        for (j = 0; j < 32; j = j + 1)
            heights[j*8 +: 8] = (j == 1) ? 8'd240 :
                                (j == 0) ? 8'd150 :
                                (j == 9) ? 8'd170 :
                                (j == 17) ? 8'd120 :
                                (8'd200 > j * 6 ? 8'd200 - j * 6 : 8'd20);
        fd = $fopen("vga_frame.txt", "w");
        for (y = 0; y < 480; y = y + 1)
            for (x = 0; x < 640; x = x + 1) begin
                px = x; py = y;
                @(posedge clk); #1;
                $fwrite(fd, "%h%h%h\n", r, g, b);
            end
        $fclose(fd);
        $finish;
    end
endmodule
