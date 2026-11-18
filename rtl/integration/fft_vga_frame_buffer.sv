`timescale 1ns / 1ps
// EC551 integration bridge: XFFT AXI output -> Ayla's BRAM-like frame read
// interface. Consume all 512 natural-order bins; expose only 0..255 for
// 32 bars x 8 bins. Full frames only. One registered read latency.
// Two banks allow a new frame to be captured while Ayla reads the old one.
// Valid/last are assumed to be AXI transfers; m_tready of this design is 1.
module fft_vga_frame_buffer (
    input  wire clk, input wire rst,
    input  wire fft_tvalid, input wire [31:0] fft_tdata,
    input  wire fft_tlast, input wire fft_tready,
    output wire frame_ready, input wire frame_ack,
    input  wire [10:0] rd_addr,
    output wire signed [15:0] rd_re,
    output wire signed [15:0] rd_im,
    output reg [31:0] accepted_frames,
    output reg [31:0] dropped_frames
);
    (* ram_style="block" *) reg [31:0] mem [0:511]; // 2 banks x 256
    reg [8:0] wr_idx;
    reg wr_bank, collecting;
    reg [1:0] ready;
    reg presenting, rd_bank;
    reg prefer_bank;
    reg [31:0] rd_word;
    wire take = fft_tvalid && fft_tready;
    wire free_bank = !ready[wr_bank] && !(presenting && rd_bank==wr_bank);
    wire store_frame_word = wr_idx == 9'd0 ? free_bank : collecting;
    assign frame_ready = presenting;
    assign rd_re = rd_word[15:0];
    assign rd_im = rd_word[31:16];

    // The register creates the single-cycle memory read latency Ayla's
    // spectrum_processor expects. The memory content is unchanged while a
    // frame is presented, so there is no read/write collision with this bank.
    always @(posedge clk) begin
        if (presenting)
            rd_word <= mem[{rd_bank, rd_addr[7:0]}];
    end

    always @(posedge clk) begin
        if (rst) begin
            wr_idx <= 0;
            wr_bank <= 0;
            collecting <= 0;
            ready <= 0;
            presenting <= 0;
            rd_bank <= 0;
            prefer_bank <= 0;
            accepted_frames <= 0;
            dropped_frames <= 0;
        end else begin
            if (take) begin
                if (wr_idx == 0)
                    collecting <= free_bank;
                if (wr_idx < 9'd256 && store_frame_word)
                    mem[{wr_bank, wr_idx[7:0]}] <= fft_tdata;
                if (fft_tlast) begin
                    if (wr_idx == 9'd511 && store_frame_word) begin
                        ready[wr_bank] <= 1;
                        accepted_frames <= accepted_frames + 1;
                    end else
                        dropped_frames <= dropped_frames + 1;
                    wr_idx <= 0;
                    wr_bank <= !wr_bank;
                    collecting <= 0;
                end else if (wr_idx < 9'd511)
                    wr_idx <= wr_idx + 1;
            end
            if (presenting) begin
                if (frame_ack) begin
                    ready[rd_bank] <= 0;
                    presenting <= 0;
                    prefer_bank <= !rd_bank;
                end
            end else if (ready[prefer_bank]) begin
                rd_bank <= prefer_bank;
                presenting <= 1;
            end else if (ready[!prefer_bank]) begin
                rd_bank <= !prefer_bank;
                presenting <= 1;
            end
        end
    end
endmodule
