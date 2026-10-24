// board_top.v
// Board test for the FFT buffer mock on the Nexys A7-100T.
// Reads every test frame from the mock, finds the peak bin, and shows it on the LEDs.
//
//   LED[10:0]  = peak bin in binary   (frame 1 -> 43, frame 2 -> 128)
//   LED[13]    = PASS light (on when the peak matches expected_peaks.mem)
//   LED[15:14] = which test frame is showing (0, 1, 2)
//
// Press CPU RESET (red button) to start over.
`timescale 1ns / 1ps

module board_top #(
    parameter NFRAMES     = 3,
    parameter WAIT_CYCLES = 200_000_000     // 2 s per frame at 100 MHz, so you can see it
)(
    input  wire        CLK100MHZ,
    input  wire        CPU_RESETN,          // active low
    output wire [15:0] LED
);
    localparam NBINS = 1025;

    wire clk = CLK100MHZ;
    wire rst = ~CPU_RESETN;

    // ---------------- Mock buffer ----------------
    reg  [10:0] rd_addr;
    wire signed [15:0] rd_re, rd_im;
    wire frame_ready;
    reg  frame_ack;

    fft_buffer_mock #(
        .NFRAMES(NFRAMES),
        .WAIT_CYCLES(WAIT_CYCLES),
        .MEM_FILE("frames.mem")
    ) mock (
        .clk(clk), .rst(rst),
        .rd_addr(rd_addr), .rd_re(rd_re), .rd_im(rd_im),
        .frame_ready(frame_ready), .frame_ack(frame_ack)
    );

    // ---------------- Answer key ----------------
    reg [10:0] expected [0:NFRAMES-1];
    initial $readmemh("expected_peaks.mem", expected);

    // ---------------- Peak finder ----------------
    // Data comes back 1 clock after the address, so remember
    // the address from last cycle (addr_d) to know which bin the data is for.
    localparam S_IDLE = 2'd0, S_SCAN = 2'd1, S_ACK = 2'd2, S_WAITLOW = 2'd3;
    reg  [1:0]  state;
    reg  [10:0] addr_d;
    reg         valid_d;
    reg  [31:0] best_power;
    reg  [10:0] best_bin;
    reg  [1:0]  frame_cnt;

    reg  [10:0] shown_bin;
    reg  [1:0]  shown_frame;
    reg         shown_pass;

    wire signed [31:0] re2 = rd_re * rd_re;
    wire signed [31:0] im2 = rd_im * rd_im;
    wire [31:0] power = re2 + im2;          // always >= 0

    always @(posedge clk) begin
        if (rst) begin
            state       <= S_IDLE;
            rd_addr     <= 0;
            addr_d      <= 0;
            valid_d     <= 0;
            frame_ack   <= 0;
            best_power  <= 0;
            best_bin    <= 0;
            frame_cnt   <= 0;
            shown_bin   <= 0;
            shown_frame <= 0;
            shown_pass  <= 0;
        end else begin
            frame_ack <= 0;
            case (state)
                S_IDLE: begin
                    if (frame_ready) begin
                        rd_addr    <= 0;
                        valid_d    <= 0;
                        best_power <= 0;
                        best_bin   <= 0;
                        state      <= S_SCAN;
                    end
                end

                S_SCAN: begin
                    // 1) check the data that just arrived (for address addr_d)
                    if (valid_d && power > best_power) begin
                        best_power <= power;
                        best_bin   <= addr_d;
                    end
                    // 2) send the next address, or finish
                    if (valid_d && addr_d == NBINS - 1) begin
                        state <= S_ACK;
                    end else begin
                        addr_d  <= rd_addr;
                        valid_d <= (rd_addr <= NBINS - 1);
                        if (rd_addr < NBINS - 1) rd_addr <= rd_addr + 1;
                    end
                end

                S_ACK: begin
                    shown_bin   <= best_bin;
                    shown_frame <= frame_cnt;
                    shown_pass  <= (best_bin == expected[frame_cnt]);
                    frame_cnt   <= (frame_cnt == NFRAMES - 1) ? 0 : frame_cnt + 1;
                    frame_ack   <= 1;           // 1-cycle pulse
                    state       <= S_WAITLOW;
                end

                S_WAITLOW: begin                // wait for the mock to drop frame_ready
                    if (!frame_ready) state <= S_IDLE;
                end
            endcase
        end
    end

    assign LED[10:0]  = shown_bin;
    assign LED[12:11] = 2'b00;
    assign LED[13]    = shown_pass;
    assign LED[15:14] = shown_frame;

endmodule
