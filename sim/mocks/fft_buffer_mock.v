// fft_buffer_mock.v
// Pretends to be the teammate's FFT output buffer.
// Same ports as the real one, but the data comes from Python-made .mem files.
`timescale 1ns / 1ps

module fft_buffer_mock #(
    parameter NFRAMES     = 3,              // how many test frames are in the file
    parameter WAIT_CYCLES = 1000,           // gap between frames (sim: small, board: ~4_270_000 @ 100 MHz)
    parameter MEM_FILE    = "frames.mem"    // made by gen_frames.py
)(
    input  wire        clk,
    input  wire        rst,
    // read port (looks like block RAM)
    input  wire [10:0] rd_addr,             // bin number 0..1024
    output reg  signed [15:0] rd_re,
    output reg  signed [15:0] rd_im,
    // handshake
    output reg         frame_ready,
    input  wire        frame_ack
);

    // ---------------------------------------------------------------
    // 1. Memory: every frame gets 2,048 slots (only 1,025 used).
    //    Power-of-2 spacing means address = {frame number, rd_addr}.
    // ---------------------------------------------------------------
    localparam STRIDE_BITS = 11;            // 2^11 = 2048 slots per frame
    localparam FRAME_BITS  = (NFRAMES > 1) ? $clog2(NFRAMES) : 1;

    reg [31:0] mem [0:NFRAMES*(1<<STRIDE_BITS)-1];

    initial begin
        $readmemh(MEM_FILE, mem);           // Python -> Verilog bridge
    end

    // ---------------------------------------------------------------
    // 2. Which test frame is being offered right now
    // ---------------------------------------------------------------
    reg [FRAME_BITS-1:0] frame_idx;

    // ---------------------------------------------------------------
    // 3. Read port: 1-cycle latency, like real BRAM.
    //    Word layout: [31:16] = Im, [15:0] = Re
    // ---------------------------------------------------------------
    reg [31:0] word;
    always @(posedge clk) begin
        word  <= mem[{frame_idx, rd_addr}];
    end
    always @(*) begin
        rd_re = word[15:0];
        rd_im = word[31:16];
    end

    // ---------------------------------------------------------------
    // 4. Handshake state machine: WAIT -> READY -> (ack) -> WAIT ...
    // ---------------------------------------------------------------
    localparam S_WAIT  = 1'b0;
    localparam S_READY = 1'b1;

    reg        state;
    reg [31:0] wait_cnt;

    always @(posedge clk) begin
        if (rst) begin
            state       <= S_WAIT;
            wait_cnt    <= 0;
            frame_idx   <= 0;
            frame_ready <= 1'b0;
        end else begin
            case (state)
                S_WAIT: begin
                    if (wait_cnt == WAIT_CYCLES - 1) begin
                        wait_cnt    <= 0;
                        frame_ready <= 1'b1;            // "a frame is available"
                        state       <= S_READY;
                    end else begin
                        wait_cnt <= wait_cnt + 1;
                    end
                end
                S_READY: begin
                    if (frame_ack) begin                // consumer is done
                        frame_ready <= 1'b0;
                        frame_idx   <= (frame_idx == NFRAMES - 1) ? 0 : frame_idx + 1;
                        state       <= S_WAIT;
                    end
                end
            endcase
        end
    end

endmodule
