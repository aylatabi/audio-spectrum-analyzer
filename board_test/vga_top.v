// Nexys A7: mock FFT buffer -> spectrum_processor -> VGA (32 bars).
// DSP @ 100 MHz; VGA timing @ 25 MHz pixel clock. Heights cross via toggle sync.
`timescale 1ns / 1ps

module vga_top #(
    parameter NFRAMES      = 24,
    parameter WAIT_CYCLES  = 15_000_000, // ~0.15 s between frames @ 100 MHz (demo pace)
    parameter SMOOTH_DIV   = 250_000,    // smooth tick ~10 ms @ 25 MHz pix_clk
    parameter ATTACK_STEP  = 8'd6,      // pixels per tick when rising
    parameter DECAY_STEP   = 8'd1       // pixels per tick when falling
)(
    input  wire       clk_100mhz,
    output wire       vga_hs,
    output wire       vga_vs,
    output wire [3:0] vga_r,
    output wire [3:0] vga_g,
    output wire [3:0] vga_b
);

    wire pix_clk;
    wire pll_locked;
    wire reset = ~pll_locked;
    wire dsp_rst = reset;

    pll_25mhz u_pll (
        .clk_100mhz (clk_100mhz),
        .clk_25mhz  (pix_clk),
        .locked     (pll_locked)
    );

    // --- mock FFT buffer + spectrum @ 100 MHz ---
    wire [10:0] rd_addr;
    wire signed [15:0] rd_re, rd_im;
    wire        frame_ready;
    wire        frame_ack;
    wire        frame_done;
    wire [4:0]  bar_rd_idx;
    wire [7:0]  bar_rd_height;
    wire [10:0] peak_bin;

    fft_buffer_mock #(
        .NFRAMES     (NFRAMES),
        .WAIT_CYCLES (WAIT_CYCLES),
        .MEM_FILE    ("frames.mem")
    ) u_mock (
        .clk         (clk_100mhz),
        .rst         (dsp_rst),
        .rd_addr     (rd_addr),
        .rd_re       (rd_re),
        .rd_im       (rd_im),
        .frame_ready (frame_ready),
        .frame_ack   (frame_ack)
    );

    spectrum_processor u_spectrum (
        .clk          (clk_100mhz),
        .rst          (dsp_rst),
        .frame_ready  (frame_ready),
        .frame_ack    (frame_ack),
        .rd_addr      (rd_addr),
        .rd_re        (rd_re),
        .rd_im        (rd_im),
        .bar_rd_idx   (bar_rd_idx),
        .bar_rd_height(bar_rd_height),
        .peak_bin     (peak_bin),
        .frame_done   (frame_done)
    );

    // Latch 32 bar heights on 100 MHz after each processed frame.
    reg [7:0] heights_dsp [0:31];
    reg [4:0] cap_idx;
    reg       cap_active;
    reg       xfer_toggle;

    assign bar_rd_idx = cap_active ? cap_idx : 5'd0;

    integer hi;
    always @(posedge clk_100mhz) begin
        if (dsp_rst) begin
            cap_active  <= 1'b0;
            cap_idx     <= 5'd0;
            xfer_toggle <= 1'b0;
        end else if (frame_done) begin
            cap_active <= 1'b1;
            cap_idx    <= 5'd0;
        end else if (cap_active) begin
            heights_dsp[cap_idx] <= bar_rd_height;
            if (cap_idx == 5'd31) begin
                cap_active  <= 1'b0;
                xfer_toggle <= ~xfer_toggle;
            end else
                cap_idx <= cap_idx + 5'd1;
        end
    end

    // Target heights in pixel domain; display heights follow with attack / release.
    reg [7:0] heights_target [0:31];
    reg [7:0] heights_smooth [0:31];
    reg       xfer_sync0, xfer_sync1, xfer_sync2;
    reg       xfer_seen;
    reg [31:0] smooth_cnt;

    always @(posedge pix_clk) begin
        if (reset) begin
            xfer_sync0 <= 1'b0;
            xfer_sync1 <= 1'b0;
            xfer_sync2 <= 1'b0;
            xfer_seen  <= 1'b0;
            smooth_cnt <= 32'd0;
            for (hi = 0; hi < 32; hi = hi + 1) begin
                heights_target[hi] <= 8'd0;
                heights_smooth[hi] <= 8'd0;
            end
        end else begin
            xfer_sync0 <= xfer_toggle;
            xfer_sync1 <= xfer_sync0;
            xfer_sync2 <= xfer_sync1;
            if (xfer_sync1 != xfer_seen) begin
                xfer_seen <= xfer_sync1;
                for (hi = 0; hi < 32; hi = hi + 1)
                    heights_target[hi] <= heights_dsp[hi];
            end

            if (smooth_cnt == SMOOTH_DIV - 1)
                smooth_cnt <= 32'd0;
            else
                smooth_cnt <= smooth_cnt + 32'd1;

            if (smooth_cnt == SMOOTH_DIV - 1) begin
                for (hi = 0; hi < 32; hi = hi + 1) begin
                    if (heights_target[hi] > heights_smooth[hi]) begin
                        if (heights_smooth[hi] + ATTACK_STEP >= heights_target[hi])
                            heights_smooth[hi] <= heights_target[hi];
                        else
                            heights_smooth[hi] <= heights_smooth[hi] + ATTACK_STEP;
                    end else if (heights_target[hi] < heights_smooth[hi]) begin
                        if (heights_smooth[hi] <= heights_target[hi] + DECAY_STEP)
                            heights_smooth[hi] <= heights_target[hi];
                        else
                            heights_smooth[hi] <= heights_smooth[hi] - DECAY_STEP;
                    end
                end
            end
        end
    end

    // --- VGA @ 25 MHz ---
    wire       video_active;
    wire [9:0] pixel_x;
    wire [9:0] pixel_y;

    wire [255:0] band_heights_flat;
    genvar gi;
    generate
        for (gi = 0; gi < 32; gi = gi + 1)
            assign band_heights_flat[gi * 8 +: 8] = heights_smooth[gi];
    endgenerate

    vga_timing u_timing (
        .pix_clk      (pix_clk),
        .reset        (reset),
        .hsync        (vga_hs),
        .vsync        (vga_vs),
        .video_active (video_active),
        .pixel_x      (pixel_x),
        .pixel_y      (pixel_y)
    );

    vga_bars u_bars (
        .pix_clk       (pix_clk),
        .reset         (reset),
        .video_active  (video_active),
        .pixel_x       (pixel_x),
        .pixel_y       (pixel_y),
        .tone_mode     (1'b0),
        .band_heights  (band_heights_flat),
        .vga_r         (vga_r),
        .vga_g         (vga_g),
        .vga_b         (vga_b)
    );

endmodule
