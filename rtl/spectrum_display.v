// spectrum_display.v
// Everything after the FFT: stream buffer -> spectrum_processor -> 32 bar
// heights -> clock crossing -> attack/release smoothing -> VGA.
//
// Input is the FFT output stream (Xilinx xfft m_axis_data style), in the
// DSP clock domain. Same datapath as board_test/vga_top.v, but fed by
// fft_stream_buffer instead of the .mem mock.
`timescale 1ns / 1ps

module spectrum_display #(
    parameter USE_INDEX   = 0,          // 1: use s_axis_tuser as bin address (bit-reversed FFT output)
    parameter SMOOTH_DIV  = 250_000,    // smooth tick ~10 ms @ 25 MHz pix_clk
    parameter ATTACK_STEP = 8'd6,       // pixels per tick when rising
    parameter DECAY_STEP  = 8'd1        // pixels per tick when falling
)(
    // DSP domain (100 MHz)
    input  wire        dsp_clk,
    input  wire        dsp_rst,
    input  wire [31:0] s_axis_tdata,    // {Im[15:0], Re[15:0]}
    input  wire        s_axis_tvalid,
    input  wire        s_axis_tlast,
    input  wire [15:0] s_axis_tuser,
    output wire        s_axis_tready,

    // pixel domain (25 MHz)
    input  wire        pix_clk,
    input  wire        pix_rst,
    output wire        vga_hs,
    output wire        vga_vs,
    output wire [3:0]  vga_r,
    output wire [3:0]  vga_g,
    output wire [3:0]  vga_b,

    // status (DSP domain) -- wire to LEDs for bring-up
    output reg         frame_heartbeat, // toggles every 32 processed frames (~1.5 Hz at 93.75 fps)
    output reg         dropped_seen,    // sticky: a frame was dropped
    output wire        len_err,         // sticky: a frame had the wrong number of bins
    output wire [10:0] peak_bin         // loudest bin of the last frame
);

    // --- FFT stream -> frame buffer -> spectrum ---
    wire [10:0] rd_addr;
    wire signed [15:0] rd_re, rd_im;
    wire        frame_ready, frame_ack, frame_done, frame_dropped;
    wire [4:0]  bar_rd_idx;
    wire [7:0]  bar_rd_height;

    fft_stream_buffer #(
        .NBINS_LOG2 (9),
        .USE_INDEX  (USE_INDEX)
    ) u_fbuf (
        .clk           (dsp_clk),
        .rst           (dsp_rst),
        .s_axis_tdata  (s_axis_tdata),
        .s_axis_tvalid (s_axis_tvalid),
        .s_axis_tlast  (s_axis_tlast),
        .s_axis_tuser  (s_axis_tuser),
        .s_axis_tready (s_axis_tready),
        .rd_addr       (rd_addr),
        .rd_re         (rd_re),
        .rd_im         (rd_im),
        .frame_ready   (frame_ready),
        .frame_ack     (frame_ack),
        .frame_dropped (frame_dropped),
        .len_err       (len_err)
    );

    spectrum_processor u_spectrum (
        .clk          (dsp_clk),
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

    // --- status ---
    reg [4:0] hb_cnt;
    always @(posedge dsp_clk) begin
        if (dsp_rst) begin
            hb_cnt          <= 0;
            frame_heartbeat <= 0;
            dropped_seen    <= 0;
        end else begin
            if (frame_done) begin
                hb_cnt <= hb_cnt + 1'b1;
                if (hb_cnt == 5'd31) frame_heartbeat <= ~frame_heartbeat;
            end
            if (frame_dropped) dropped_seen <= 1'b1;
        end
    end

    // --- latch 32 bar heights after each processed frame (DSP domain) ---
    reg [7:0] heights_dsp [0:31];
    reg [4:0] cap_idx;
    reg       cap_active;
    reg       xfer_toggle;

    assign bar_rd_idx = cap_active ? cap_idx : 5'd0;

    integer hi;
    always @(posedge dsp_clk) begin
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

    // --- pixel domain: toggle-synced copy, then attack / release ---
    reg [7:0]  heights_target [0:31];
    reg [7:0]  heights_smooth [0:31];
    reg        xfer_sync0, xfer_sync1;
    reg        xfer_seen;
    reg [31:0] smooth_cnt;

    always @(posedge pix_clk) begin
        if (pix_rst) begin
            xfer_sync0 <= 1'b0;
            xfer_sync1 <= 1'b0;
            xfer_seen  <= 1'b0;
            smooth_cnt <= 32'd0;
            for (hi = 0; hi < 32; hi = hi + 1) begin
                heights_target[hi] <= 8'd0;
                heights_smooth[hi] <= 8'd0;
            end
        end else begin
            xfer_sync0 <= xfer_toggle;
            xfer_sync1 <= xfer_sync0;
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

    // --- VGA ---
    wire       video_active;
    wire [9:0] pixel_x, pixel_y;

    wire [255:0] band_heights_flat;
    genvar gi;
    generate
        for (gi = 0; gi < 32; gi = gi + 1)
            assign band_heights_flat[gi * 8 +: 8] = heights_smooth[gi];
    endgenerate

    vga_timing u_timing (
        .pix_clk      (pix_clk),
        .reset        (pix_rst),
        .hsync        (vga_hs),
        .vsync        (vga_vs),
        .video_active (video_active),
        .pixel_x      (pixel_x),
        .pixel_y      (pixel_y)
    );

    vga_bars u_bars (
        .pix_clk      (pix_clk),
        .reset        (pix_rst),
        .video_active (video_active),
        .pixel_x      (pixel_x),
        .pixel_y      (pixel_y),
        .band_heights (band_heights_flat),
        .vga_r        (vga_r),
        .vga_g        (vga_g),
        .vga_b        (vga_b)
    );

endmodule
