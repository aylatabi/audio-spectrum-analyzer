// vga_labels.v -- text overlay for the 32-bar spectrum display (640x480).
//
//   y  14..29   "AUDIO SPECTRUM" title (2x scale), mode indicator on the right
//   y 444       axis line, ticks every 4 bars (3 kHz)
//   y 450..457  tick labels 0 3 6 ... 24
//   y 465..472  "FREQUENCY (kHz)" caption, "750 Hz / BAR" on the right
//
// Purely combinational from pixel_x / pixel_y; vga_bars registers the result.
`timescale 1ns / 1ps

module vga_labels (
    input  wire [9:0] pixel_x,
    input  wire [9:0] pixel_y,
    input  wire       tone_mode,      // 1 = test tone, 0 = live mic
    output reg        on,
    output reg  [3:0] r,
    output reg  [3:0] g,
    output reg  [3:0] b
);
    // ---------------- layout ----------------
    localparam TITLE_X = 16,  TITLE_Y = 14;           // 2x scale: 16x16 cells
    localparam MODE_X  = 480, MODE_Y  = 18;           // 18 chars, ends at x=623
    localparam AXIS_Y  = 444;
    localparam TICK_Y  = 450;
    localparam CAP_Y   = 465;
    localparam CAP_X   = 260;                          // 15 chars centred on 320
    localparam BPB_X   = 528;                          // 12 chars, ends at x=623

    localparam [8*14-1:0] TITLE   = "AUDIO SPECTRUM";
    localparam [8*18-1:0] MODE_MIC  = "          LIVE MIC";
    localparam [8*18-1:0] MODE_TONE = "TEST TONE 937.5 Hz";
    localparam [8*15-1:0] CAPTION = "FREQUENCY (kHz)";
    localparam [8*12-1:0] BPB     = "750 Hz / BAR";

    wire [9:0] x = pixel_x;
    wire [9:0] y = pixel_y;

    // ---------------- which character is under this pixel ----------------
    reg [7:0] ch;
    reg [2:0] grow, gcol;
    reg       in_text;
    reg [1:0] which;               // 0 title, 1 mode, 2 tick label, 3 caption
    reg [9:0] dx;

    // tick labels: k = 0..8 at bar boundaries (x = 80k - 2, clamped at edges)
    function [9:0] tick_x;  input [3:0] k;
        tick_x = (k == 0) ? 10'd0 : (k == 8) ? 10'd638 : (k * 80 - 2);
    endfunction
    function [9:0] label_x0;  input [3:0] k;   // left edge of label k
        case (k)
            0: label_x0 = 0;    1: label_x0 = 74;   2: label_x0 = 154;
            3: label_x0 = 234;  4: label_x0 = 310;  5: label_x0 = 390;
            6: label_x0 = 470;  7: label_x0 = 550;  default: label_x0 = 624;
        endcase
    endfunction
    function [15:0] label_txt;  input [3:0] k;  // two chars, " " padded
        case (k)
            0: label_txt = "0 ";  1: label_txt = "3 ";  2: label_txt = "6 ";
            3: label_txt = "9 ";  4: label_txt = "12";  5: label_txt = "15";
            6: label_txt = "18";  7: label_txt = "21";  default: label_txt = "24";
        endcase
    endfunction

    integer k;
    reg [9:0] lx;
    reg [15:0] lt;
    always @(*) begin
        ch = " "; grow = 0; gcol = 0; in_text = 0; which = 0; dx = 0; lx = 0; lt = 0;

        if (y >= TITLE_Y && y < TITLE_Y + 16 && x >= TITLE_X && x < TITLE_X + 14*16) begin
            dx      = x - TITLE_X;
            ch      = TITLE[(13 - dx[9:4]) * 8 +: 8];
            grow    = (y - TITLE_Y) >> 1;
            gcol    = dx[3:1];
            in_text = 1; which = 0;
        end else if (y >= MODE_Y && y < MODE_Y + 8 && x >= MODE_X && x < MODE_X + 18*8) begin
            dx      = x - MODE_X;
            ch      = tone_mode ? MODE_TONE[(17 - dx[9:3]) * 8 +: 8]
                                : MODE_MIC [(17 - dx[9:3]) * 8 +: 8];
            grow    = y - MODE_Y;
            gcol    = dx[2:0];
            in_text = 1; which = 1;
        end else if (y >= TICK_Y && y < TICK_Y + 8) begin
            for (k = 0; k <= 8; k = k + 1) begin
                lx = label_x0(k);
                if (x >= lx && x < lx + 16) begin
                    dx      = x - lx;
                    lt      = label_txt(k);
                    ch      = dx[3] ? lt[7:0] : lt[15:8];
                    grow    = y - TICK_Y;
                    gcol    = dx[2:0];
                    in_text = 1; which = 2;
                end
            end
        end else if (y >= CAP_Y && y < CAP_Y + 8) begin
            if (x >= CAP_X && x < CAP_X + 15*8) begin
                dx = x - CAP_X;
                ch = CAPTION[(14 - dx[9:3]) * 8 +: 8];
                in_text = 1;
            end else if (x >= BPB_X && x < BPB_X + 12*8) begin
                dx = x - BPB_X;
                ch = BPB[(11 - dx[9:3]) * 8 +: 8];
                in_text = 1;
            end
            grow = y - CAP_Y;
            gcol = dx[2:0];
            which = 3;
        end
    end

    wire [7:0] glyph_row;
    vga_font8x8 u_font (.ch(ch), .row(grow), .bits(glyph_row));
    wire text_px = in_text && glyph_row[7 - gcol];

    // ---------------- non-text decorations ----------------
    reg is_tick;
    integer t;
    always @(*) begin
        is_tick = 0;
        for (t = 0; t <= 8; t = t + 1)
            if (x == tick_x(t)) is_tick = 1;
    end
    wire axis_px = (y == AXIS_Y) || (is_tick && y > AXIS_Y && y <= AXIS_Y + 3);

    // mode dot (6x6, rounded corners) left of the mode text
    wire [9:0] dot_x0 = tone_mode ? 10'd468 : 10'd548;
    wire [9:0] ddx = x - dot_x0;
    wire [9:0] ddy = y - (MODE_Y + 1);
    wire in_dot_box = (x >= dot_x0) && (x < dot_x0 + 6) && (y >= MODE_Y + 1) && (y < MODE_Y + 7);
    wire dot_corner = (ddx == 0 || ddx == 5) && (ddy == 0 || ddy == 5);
    wire dot_px = in_dot_box && !dot_corner;

    // ---------------- colour ----------------
    always @(*) begin
        on = 1; r = 0; g = 0; b = 0;
        if (text_px) begin
            case (which)
                2'd0: begin r = 4'hF; g = 4'hD; b = 4'hF; end   // title: pale pink-white
                2'd1: begin r = 4'hC; g = 4'hC; b = 4'hE; end   // mode text
                2'd2: begin r = 4'hB; g = 4'hB; b = 4'hD; end   // tick labels
                default: begin r = 4'h7; g = 4'h7; b = 4'h9; end // caption
            endcase
        end else if (dot_px) begin
            if (tone_mode) begin r = 4'h4; g = 4'hA; b = 4'hF; end   // blue: tone
            else           begin r = 4'hF; g = 4'h3; b = 4'h5; end   // red: live
        end else if (axis_px) begin
            r = 4'h5; g = 4'h5; b = 4'h7;
        end else begin
            on = 0;
        end
    end
endmodule
