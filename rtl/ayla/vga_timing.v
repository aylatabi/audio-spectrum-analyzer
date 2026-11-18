// 640x480 @ ~60 Hz, 25 MHz pixel clock (standard VESA-style timing).
`timescale 1ns / 1ps

module vga_timing (
    input  wire       pix_clk,
    input  wire       reset,
    output reg        hsync,
    output reg        vsync,
    output reg        video_active,
    output reg  [9:0] pixel_x,
    output reg  [9:0] pixel_y
);

    localparam H_ACTIVE = 640;
    localparam H_FP     = 16;
    localparam H_SYNC   = 96;
    localparam H_BP     = 48;
    localparam H_TOTAL  = 800;

    localparam V_ACTIVE = 480;
    localparam V_FP     = 11;
    localparam V_SYNC   = 2;
    localparam V_BP     = 32;
    localparam V_TOTAL  = 525;

    localparam H_SYNC_START = H_ACTIVE + H_FP;                    // 656
    localparam H_SYNC_END   = H_SYNC_START + H_SYNC;             // 752
    localparam V_SYNC_START = V_ACTIVE + V_FP;                   // 491
    localparam V_SYNC_END   = V_SYNC_START + V_SYNC;             // 493

    reg [9:0] h_cnt;
    reg [9:0] v_cnt;

    always @(posedge pix_clk) begin
        if (reset) begin
            h_cnt <= 10'd0;
            v_cnt <= 10'd0;
        end else if (h_cnt == H_TOTAL - 1) begin
            h_cnt <= 10'd0;
            if (v_cnt == V_TOTAL - 1)
                v_cnt <= 10'd0;
            else
                v_cnt <= v_cnt + 10'd1;
        end else begin
            h_cnt <= h_cnt + 10'd1;
        end
    end

    always @(posedge pix_clk) begin
        hsync        <= ~((h_cnt >= H_SYNC_START) && (h_cnt < H_SYNC_END));
        vsync        <= ~((v_cnt >= V_SYNC_START) && (v_cnt < V_SYNC_END));
        video_active <= (h_cnt < H_ACTIVE) && (v_cnt < V_ACTIVE);
        pixel_x      <= h_cnt;
        pixel_y      <= v_cnt;
    end

endmodule
