`timescale 1ns / 1ps
// Tone-only top for Nexys A7-100T: 48 kHz PCM -> real XFFT -> UART + VGA.
// This is NOT the final microphone top. See docs/SAM_HANDOFF.md.
// No Zynq, PS, EMIO, ARM, Vitis, board preset or Pmod needed.
module nexys_fft_vga_top (
    input wire clk_100mhz,
    output wire uart_txd_out,
    output wire vga_hs, output wire vga_vs,
    output wire [3:0] vga_r, output wire [3:0] vga_g, output wire [3:0] vga_b,
    output wire [3:0] led
);
    wire pix_clk, pll_locked;
    pll_25mhz u_pll (
        .clk_100mhz(clk_100mhz), .clk_25mhz(pix_clk), .locked(pll_locked)
    );

    reg [2:0] dsp_reset_shift = 0;
    always @(posedge clk_100mhz or negedge pll_locked) begin
        if (!pll_locked) dsp_reset_shift <= 0;
        else dsp_reset_shift <= {dsp_reset_shift[1:0], 1'b1};
    end
    wire reset = !dsp_reset_shift[2];
    reg [2:0] pix_reset_shift = 0;
    always @(posedge pix_clk or negedge pll_locked) begin
        if (!pll_locked) pix_reset_shift <= 0;
        else pix_reset_shift <= {pix_reset_shift[1:0],1'b1};
    end
    wire pix_reset = !pix_reset_shift[2];

    // Reuse the exactly verified Zybo tone generator and FFT formatter.
    wire [31:0] tone_data, lost_tone_samples;
    wire tone_valid, tone_last;
    pcm_sine_axi_source #(.CLOCK_HZ(100000000), .SAMPLE_HZ(48000)) u_tone (
        .clk(clk_100mhz), .reset(reset), .tready(1'b1),
        .tvalid(tone_valid), .tdata(tone_data), .tlast(tone_last),
        .lost_samples(lost_tone_samples)
    );

    wire [23:0] cfg_data;
    wire cfg_valid, cfg_ready;
    wire [31:0] fft_in_data, fft_out_data;
    wire fft_in_valid, fft_in_last, fft_in_ready;
    wire fft_out_valid, fft_out_last, fft_out_ready;
    wire [15:0] frames_uart, drops_uart;
    wire transmitting;
    wire [31:0] pcm_complete, pcm_dropped, pcm_to_fft;
    fft_live_pipeline #(.CLOCK_HZ(100000000), .BAUD(2000000)) u_pipeline (
        .clk(clk_100mhz), .reset(reset),
        .pcm_valid(tone_valid), .pcm_sample(tone_data[15:0]),
        .cfg_tdata(cfg_data), .cfg_tvalid(cfg_valid), .cfg_tready(cfg_ready),
        .s_tdata(fft_in_data), .s_tvalid(fft_in_valid),
        .s_tlast(fft_in_last), .s_tready(fft_in_ready),
        .m_tdata(fft_out_data), .m_tvalid(fft_out_valid),
        .m_tlast(fft_out_last), .m_tready(fft_out_ready),
        .uart_txd(uart_txd_out), .uart_frames_sent(frames_uart),
        .uart_frames_dropped(drops_uart), .uart_transmitting(transmitting),
        .pcm_frames_complete(pcm_complete),
        .pcm_frames_dropped(pcm_dropped), .pcm_frames_to_fft(pcm_to_fft)
    );

    xfft_00 u_fft (
        .aclk(clk_100mhz), .aresetn(!reset),
        .s_axis_config_tdata(cfg_data), .s_axis_config_tvalid(cfg_valid),
        .s_axis_config_tready(cfg_ready),
        .s_axis_data_tdata(fft_in_data), .s_axis_data_tvalid(fft_in_valid),
        .s_axis_data_tlast(fft_in_last), .s_axis_data_tready(fft_in_ready),
        .m_axis_data_tdata(fft_out_data), .m_axis_data_tvalid(fft_out_valid),
        .m_axis_data_tlast(fft_out_last), .m_axis_data_tready(fft_out_ready)
    );

    wire frame_ready, frame_ack, frame_done;
    wire [10:0] rd_addr, peak_bin;
    wire signed [15:0] rd_re, rd_im;
    wire [4:0] bar_rd_idx;
    wire [7:0] bar_rd_height;
    wire [31:0] vga_frames, vga_drops;
    fft_vga_frame_buffer u_fft_vga (
        .clk(clk_100mhz), .rst(reset),
        .fft_tvalid(fft_out_valid), .fft_tdata(fft_out_data),
        .fft_tlast(fft_out_last), .fft_tready(fft_out_ready),
        .frame_ready(frame_ready), .frame_ack(frame_ack),
        .rd_addr(rd_addr), .rd_re(rd_re), .rd_im(rd_im),
        .accepted_frames(vga_frames), .dropped_frames(vga_drops)
    );

    // Ayla's original spectrum_processor is UNMODIFIED.
    spectrum_processor u_spectrum (
        .clk(clk_100mhz), .rst(reset),
        .frame_ready(frame_ready), .frame_ack(frame_ack),
        .rd_addr(rd_addr), .rd_re(rd_re), .rd_im(rd_im),
        .bar_rd_idx(bar_rd_idx), .bar_rd_height(bar_rd_height),
        .peak_bin(peak_bin), .frame_done(frame_done)
    );

    // Adapted from Ayla's original vga_top.v: 32 bar heights captured in
    // 100 MHz clock domain, transferred by a synchronized toggle into the
    // 25 MHz VGA clock domain and smoothed before display.
    reg [7:0] heights_dsp [0:31];
    reg [4:0] cap_idx;
    reg cap_active, xfer_toggle;
    assign bar_rd_idx = cap_active ? cap_idx : 5'd0;
    always @(posedge clk_100mhz) begin
        if (reset) begin
            cap_active <= 0;
            cap_idx <= 0;
            xfer_toggle <= 0;
        end else if (frame_done) begin
            cap_active <= 1;
            cap_idx <= 0;
        end else if (cap_active) begin
            heights_dsp[cap_idx] <= bar_rd_height;
            if (cap_idx == 5'd31) begin
                cap_active <= 0;
                xfer_toggle <= !xfer_toggle;
            end else cap_idx <= cap_idx + 1'b1;
        end
    end
    reg [7:0] heights_target [0:31];
    reg [7:0] heights_smooth [0:31];
    reg toggle_s0, toggle_s1, toggle_s2, toggle_seen;
    reg [31:0] smooth_cnt;
    integer hi;
    always @(posedge pix_clk) begin
        if (pix_reset) begin
            toggle_s0 <= 0; toggle_s1 <= 0; toggle_s2 <= 0;
            toggle_seen <= 0;
            smooth_cnt <= 0;
            for (hi=0; hi<32; hi=hi+1) begin
                heights_target[hi] <= 0;
                heights_smooth[hi] <= 0;
            end
        end else begin
            toggle_s0 <= xfer_toggle;
            toggle_s1 <= toggle_s0;
            toggle_s2 <= toggle_s1;
            if (toggle_s2 != toggle_seen) begin
                toggle_seen <= toggle_s2;
                for (hi=0; hi<32; hi=hi+1)
                    heights_target[hi] <= heights_dsp[hi];
            end
            if (smooth_cnt == 32'd249999) smooth_cnt <= 0;
            else smooth_cnt <= smooth_cnt + 1;
            if (smooth_cnt == 32'd249999) begin
                for (hi=0; hi<32; hi=hi+1) begin
                    if (heights_target[hi] > heights_smooth[hi]) begin
                        if ({1'b0,heights_smooth[hi]} + 9'd6 >= {1'b0,heights_target[hi]})
                            heights_smooth[hi] <= heights_target[hi];
                        else heights_smooth[hi] <= heights_smooth[hi] + 8'd6;
                    end else if (heights_target[hi] < heights_smooth[hi]) begin
                        if (heights_smooth[hi] <= heights_target[hi] + 8'd1)
                            heights_smooth[hi] <= heights_target[hi];
                        else heights_smooth[hi] <= heights_smooth[hi] - 8'd1;
                    end
                end
            end
        end
    end
    wire [255:0] band_heights_flat;
    genvar g;
    generate for (g=0;g<32;g=g+1) begin : packed_bands
        assign band_heights_flat[g*8 +: 8] = heights_smooth[g];
    end endgenerate

    wire video_active;
    wire [9:0] pixel_x, pixel_y;
    vga_timing u_vga_timing (
        .pix_clk(pix_clk), .reset(pix_reset),
        .hsync(vga_hs), .vsync(vga_vs),
        .video_active(video_active), .pixel_x(pixel_x), .pixel_y(pixel_y)
    );
    vga_bars u_vga_bars (
        .pix_clk(pix_clk), .reset(pix_reset),
        .video_active(video_active), .pixel_x(pixel_x), .pixel_y(pixel_y),
        .band_heights(band_heights_flat),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b)
    );
    reg [25:0] heartbeat;
    reg ever_displayed;
    always @(posedge clk_100mhz) begin
        if (reset) begin heartbeat <= 0; ever_displayed <= 0; end
        else begin
            heartbeat <= heartbeat + 1;
            if (frame_done) ever_displayed <= 1;
        end
    end
    assign led = {(|vga_drops) | (|drops_uart) | (|pcm_dropped),
                  ever_displayed, (frames_uart!=0), heartbeat[25]};
endmodule
