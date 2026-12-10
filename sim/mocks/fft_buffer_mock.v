// fft_buffer_mock.v
// Pretends to be the teammate's FFT output buffer.
// Same ports as the real one, but the data comes from Python-made .mem files.
`timescale 1ns / 1ps

module fft_buffer_mock #(
    parameter NFRAMES      = 3,
    parameter STRIDE_BITS  = 9,             // 512 slots/frame (512-pt FFT mock)
    parameter WAIT_CYCLES  = 1000,
    parameter MEM_FILE     = "frames.mem"
)(
    input  wire        clk,
    input  wire        rst,
    // read port (looks like block RAM)
    input  wire [10:0] rd_addr,             // bin index (512-pt: 0..256)
    output reg  signed [15:0] rd_re,
    output reg  signed [15:0] rd_im,
    // handshake
    output reg         frame_ready,
    input  wire        frame_ack
);

    // ---------------------------------------------------------------
    // 1. Memory: STRIDE = 2^STRIDE_BITS slots per frame (padded; NBINS used in .mem).
    // ---------------------------------------------------------------
    localparam FRAME_STRIDE  = 1 << STRIDE_BITS;
    localparam FRAME_BITS    = (NFRAMES > 1) ? $clog2(NFRAMES) : 1;
    localparam ADDR_BITS     = STRIDE_BITS + FRAME_BITS;

    reg [31:0] mem [0:NFRAMES * FRAME_STRIDE - 1];

    initial begin
        $readmemh(MEM_FILE, mem);         // Python -> Verilog bridge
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
    wire [ADDR_BITS-1:0] mem_addr = frame_idx * FRAME_STRIDE + rd_addr;

    always @(posedge clk) begin
        word <= mem[mem_addr];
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
