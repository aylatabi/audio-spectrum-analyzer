// 32 VGA bars with gradient (pink → purple → blue) on black; gaps, caps, floor reflection,
// faint level gridlines, and a text overlay (title, mode, kHz axis) from vga_labels.
`timescale 1ns / 1ps

module vga_bars (
    input  wire         pix_clk,
    input  wire         reset,
    input  wire         video_active,
    input  wire [9:0]   pixel_x,
    input  wire [9:0]   pixel_y,
    input  wire         tone_mode,      // 1 = test tone, 0 = live mic (label only)
    input  wire [255:0] band_heights,
    output reg    [3:0] vga_r,
    output reg    [3:0] vga_g,
    output reg    [3:0] vga_b
);

    localparam NUM_BANDS   = 32;
    localparam BAR_W       = 20;
    localparam BAR_GAP     = 3;
    localparam Y_FLOOR     = 10'd400;   // bars sit on this line; y<400 is plot + sky
    localparam REFLECT_MAX = 9'd40;     // max mirror depth below floor (px); axis labels below

    wire [4:0] band     = pixel_x / BAR_W;
    wire [4:0] x_in_col = pixel_x % BAR_W;
    wire       in_col   = x_in_col < (BAR_W - BAR_GAP);

    wire [7:0] bar_h8  = band_heights[band * 8 +: 8];
    wire [8:0] bar_h   = {1'b0, bar_h8};
    wire [9:0] top_y   = Y_FLOOR - {1'b0, bar_h};
    wire       in_bar  = video_active && in_col &&
                         (pixel_y >= top_y) && (pixel_y < Y_FLOOR);

    wire [8:0] rfl_h = (bar_h > REFLECT_MAX) ? REFLECT_MAX :
                       (bar_h == 9'd0)      ? 9'd0 : bar_h;
    wire [9:0] rfl_dist  = pixel_y - Y_FLOOR;
    wire       in_reflect = video_active && in_col && (pixel_y >= Y_FLOOR) &&
                            (rfl_h != 9'd0) && (rfl_dist < {1'b0, rfl_h});

    wire       floor_line = video_active && (pixel_y == (Y_FLOOR - 10'd1));

    // Faint dashed gridlines at bar heights 64 / 128 / 192 (~19 / 39 / 58 dB)
    wire       grid_line  = video_active && !pixel_x[1] &&
                            (pixel_y == Y_FLOOR - 10'd64  ||
                             pixel_y == Y_FLOOR - 10'd128 ||
                             pixel_y == Y_FLOOR - 10'd192);

    wire       lbl_on;
    wire [3:0] lbl_r, lbl_g, lbl_b;
    vga_labels u_labels (
        .pixel_x(pixel_x), .pixel_y(pixel_y), .tone_mode(tone_mode),
        .on(lbl_on), .r(lbl_r), .g(lbl_g), .b(lbl_b)
    );

    // Horizontal gradient: warm pink (low bin) → purple (mid) → blue (high).
    wire [4:0] g_curve = (band <= 5'd16) ? {1'b0, band[3:0]} : (5'd31 - band);
    wire [3:0] grad_r  = 4'hF - band[4:1];
    wire [3:0] grad_g  = g_curve[4:1];
    wire [3:0] grad_b  = (band >= 5'd22) ? 4'hF : (4'h4 + band[4:1]);

    wire cap_line = in_bar && (pixel_y == top_y);

    // Fade reflection toward the bottom of the mirror strip.
    wire [8:0] rfl_rem = rfl_h - rfl_dist[8:0];
    wire [3:0] fade =
        (rfl_rem >= (rfl_h - (rfl_h >> 2))) ? 4'd11 :
        (rfl_rem >= (rfl_h >> 1))          ? 4'd7  :
        (rfl_rem >= (rfl_h >> 2))          ? 4'd4  : 4'd2;

    wire [7:0] refl_r = grad_r * fade;
    wire [7:0] refl_g = grad_g * fade;
    wire [7:0] refl_b = grad_b * fade;

    always @(posedge pix_clk) begin
        if (reset) begin
            vga_r <= 4'd0;
            vga_g <= 4'd0;
            vga_b <= 4'd0;
        end else if (!video_active) begin
            vga_r <= 4'd0;
            vga_g <= 4'd0;
            vga_b <= 4'd0;
        end else if (lbl_on) begin
            vga_r <= lbl_r;
            vga_g <= lbl_g;
            vga_b <= lbl_b;
        end else if (in_bar) begin
            if (cap_line) begin
                vga_r <= 4'hF;
                vga_g <= 4'hF;
                vga_b <= 4'hF;
            end else begin
                vga_r <= grad_r;
                vga_g <= grad_g;
                vga_b <= grad_b;
            end
        end else if (in_reflect) begin
            vga_r <= refl_r[7:4];
            vga_g <= refl_g[7:4];
            vga_b <= refl_b[7:4];
        end else if (floor_line) begin
            vga_r <= 4'd4;
            vga_g <= 4'd4;
            vga_b <= 4'd6;
        end else if (grid_line) begin
            vga_r <= 4'd2;
            vga_g <= 4'd2;
            vga_b <= 4'd3;
        end else begin
            vga_r <= 4'd0;
            vga_g <= 4'd0;
            vga_b <= 4'd0;
        end
    end

endmodule
