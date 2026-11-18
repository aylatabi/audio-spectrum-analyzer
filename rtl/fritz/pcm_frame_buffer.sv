// EC551: 16-bit PCM samples -> 512-point AXI-Stream frames.
// Both interfaces are synchronous to clk. For independent FPGA clocks use
// pcm_pmod_rx (included) or a properly constrained asynchronous FIFO.
// Two banks prevent an incoming frame from overwriting a frame being sent.
// If BOTH banks are occupied, an entire 512-sample frame is discarded.
// Output word = {16'h0000, two's-complement PCM}; TLAST at sample 511.
module pcm_frame_buffer (
    input  wire        clk,
    input  wire        reset,
    input  wire        pcm_valid,
    input  wire [15:0] pcm_sample,
    output wire        fft_tvalid,
    output wire [31:0] fft_tdata,
    output wire        fft_tlast,
    input  wire        fft_tready,
    output reg  [31:0] complete_frames,
    output reg  [31:0] dropped_frames,
    output reg  [31:0] output_frames
);
    // 2 x 512 x 16 bits = 16 Kibit. Distributed memory is intentional:
    // asynchronous read keeps AXI tdata stable throughout tready stalls.
    (* ram_style = "distributed" *) reg [15:0] samples [0:1023];
    reg wr_bank;
    reg [8:0] wr_index;
    reg wr_discard;
    reg [1:0] bank_ready;
    reg rd_active;
    reg rd_bank;
    reg [8:0] rd_index;
    reg prefer_bank;

    wire capture_blocked = bank_ready[wr_bank] ||
                          (rd_active && rd_bank == wr_bank);
    wire capture_ok = (wr_index == 0) ? !capture_blocked : !wr_discard;
    wire rd_fire = rd_active && fft_tready;
    wire rd_last = rd_fire && (rd_index == 9'd511);
    wire wr_last = pcm_valid && (wr_index == 9'd511);

    assign fft_tvalid = rd_active;
    assign fft_tlast = rd_active && (rd_index == 9'd511);
    assign fft_tdata = {16'h0000, samples[{rd_bank, rd_index}]};

    always @(posedge clk) begin
        if (reset) begin
            wr_bank <= 1'b0;
            wr_index <= 9'd0;
            wr_discard <= 1'b0;
            bank_ready <= 2'b00;
            rd_active <= 1'b0;
            rd_bank <= 1'b0;
            rd_index <= 9'd0;
            prefer_bank <= 1'b0;
            complete_frames <= 32'd0;
            dropped_frames <= 32'd0;
            output_frames <= 32'd0;
        end else begin
            if (pcm_valid) begin
                if (capture_ok)
                    samples[{wr_bank, wr_index}] <= pcm_sample;
                if (wr_index == 0)
                    wr_discard <= !capture_ok;
                if (wr_last) begin
                    if (capture_ok) begin
                        bank_ready[wr_bank] <= 1'b1;
                        complete_frames <= complete_frames + 1'b1;
                    end else
                        dropped_frames <= dropped_frames + 1'b1;
                    wr_bank <= ~wr_bank;
                    wr_index <= 9'd0;
                    wr_discard <= 1'b0;
                end else begin
                    wr_index <= wr_index + 1'b1;
                end
            end

            if (rd_active) begin
                if (rd_fire) begin
                    if (rd_last) begin
                        rd_index <= 9'd0;
                        rd_active <= 1'b0;
                        bank_ready[rd_bank] <= 1'b0;
                        prefer_bank <= ~rd_bank;
                        output_frames <= output_frames + 1'b1;
                    end else
                        rd_index <= rd_index + 1'b1;
                end
            end else if (bank_ready[prefer_bank]) begin
                rd_bank <= prefer_bank;
                rd_index <= 9'd0;
                rd_active <= 1'b1;
            end else if (bank_ready[~prefer_bank]) begin
                rd_bank <= ~prefer_bank;
                rd_index <= 9'd0;
                rd_active <= 1'b1;
            end
        end
    end
endmodule
