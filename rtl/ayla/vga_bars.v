// 32 VGA bars with gradient (pink → purple → blue) on black; gaps between bands.
`timescale 1ns / 1ps

module vga_bars (
    input  wire         pix_clk,
    input  wire         reset,
    input  wire         video_active,
    input  wire [9:0]   pixel_x,
    input  wire [9:0]   pixel_y,
    input  wire [255:0] band_heights,
    output reg    [3:0] vga_r,
    output reg    [3:0] vga_g,
    output reg    [3:0] vga_b
);

    localparam NUM_BANDS = 32;
    localparam BAR_W     = 20;
    localparam BAR_GAP   = 3;      // pixels between columns
    localparam Y_BASE    = 480;

    wire [4:0] band     = pixel_x / BAR_W;
    wire [4:0] x_in_col = pixel_x % BAR_W;
    wire       in_col   = x_in_col < (BAR_W - BAR_GAP);

    wire [7:0] bar_h8  = band_heights[band * 8 +: 8];
    wire [8:0] bar_h   = {1'b0, bar_h8};
    wire [9:0] top_y   = Y_BASE - {1'b0, bar_h};
    wire       in_bar  = video_active && in_col &&
                         (pixel_y >= top_y) && (pixel_y < Y_BASE);

    // Horizontal gradient: warm pink (low bin) → purple (mid) → blue (high).
    wire [4:0] g_curve = (band <= 5'd16) ? {1'b0, band[3:0]} : (5'd31 - band);
    wire [3:0] grad_r  = 4'hF - band[4:1];
    wire [3:0] grad_g  = g_curve[4:1];
    wire [3:0] grad_b  = (band >= 5'd22) ? 4'hF : (4'h4 + band[4:1]);

    wire cap_line = in_bar && (pixel_y == top_y);

    always @(posedge pix_clk) begin
        if (reset) begin
            vga_r <= 4'd0;
            vga_g <= 4'd0;
            vga_b <= 4'd0;
        end else if (!video_active) begin
            vga_r <= 4'd0;
            vga_g <= 4'd0;
            vga_b <= 4'd0;
        end else if (in_bar) begin
            if (cap_line) begin
                // Bright cap on top of each bar
                vga_r <= 4'hF;
                vga_g <= 4'hF;
                vga_b <= 4'hF;
            end else begin
                vga_r <= grad_r;
                vga_g <= grad_g;
                vga_b <= grad_b;
            end
        end else begin
            vga_r <= 4'd0;
            vga_g <= 4'd0;
            vga_b <= 4'd0;
        end
    end

endmodule
