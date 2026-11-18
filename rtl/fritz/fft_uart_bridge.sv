// Prototype FFT AXI4-Stream -> framed UART interface.
// Assumptions:
//   * FFT output has 512 complex samples per frame, NATURAL order.
//   * m_axis_data_tdata = {signed Im[15:0], signed Re[15:0]}.
//   * One tlast on index 511 (NOT index 255).
//   * 512-sample FFT frame period is ~10.667 ms for 48 kHz input.
//   * Transmitter sends first 256 bins, 1033 bytes/frame, UART 2 Mbps 8N1.
//   * Output buffer is single-frame; input frames arriving while busy are dropped.
//   * tready is permanently asserted: full FFT frame is always consumed.
// The small, asynchronous-read buffer is synthesizable but might map to
// distributed RAM rather than block RAM; use a synchronous-read buffer for BRAM.
module fft_uart_bridge #(
    parameter integer CLOCK_HZ = 100_000_000,
    parameter integer BAUD = 2_000_000
) (
    input  wire        clk,
    input  wire        reset,
    input  wire        fft_tvalid,
    input  wire [31:0] fft_tdata,
    input  wire        fft_tlast,
    output wire        fft_tready,
    output wire        uart_txd,
    output reg [15:0] frames_sent,
    output reg [15:0] frames_dropped,
    output wire        transmitting
);
    localparam integer WORDS_TO_SEND = 256;
    localparam integer PAYLOAD_BYTES = WORDS_TO_SEND * 4; // 1024
    localparam integer CHECKSUM_LO_INDEX = 7 + PAYLOAD_BYTES; // 1031
    localparam integer CHECKSUM_HI_INDEX = CHECKSUM_LO_INDEX + 1; // 1032
    localparam integer TOTAL_BYTES = CHECKSUM_HI_INDEX + 1; // 1033
    localparam [7:0] PROTOCOL_VERSION = 8'd1;

    reg [31:0] frame_words [0:WORDS_TO_SEND - 1];
    reg [8:0] fft_index;
    reg collecting;
    reg pending;
    reg [15:0] frame_sequence;
    reg [15:0] pending_sequence;
    reg [15:0] active_sequence;

    localparam [1:0] S_IDLE = 0, S_LOAD = 1, S_WAIT_BUSY = 2, S_WAIT_DONE = 3;
    reg [1:0] state;
    reg [10:0] byte_index;
    reg [15:0] crc;
    reg [7:0] tx_data;
    reg tx_start;
    wire tx_busy;

    assign fft_tready = 1'b1; // No FFT backpressure; consume or drop whole frames.
    assign transmitting = pending || state != S_IDLE;

    uart_tx #(.CLOCK_HZ(CLOCK_HZ), .BAUD(BAUD)) uart_inst (
        .clk(clk), .reset(reset), .start(tx_start),
        .data(tx_data), .tx(uart_txd), .busy(tx_busy)
    );

    function automatic [15:0] crc16_step;
        input [15:0] previous;
        input [7:0] byte_value;
        reg [15:0] c;
        integer j;
        begin
            c = previous ^ {byte_value, 8'h00};
            for (j = 0; j < 8; j = j + 1)
                c = c[15] ? ((c << 1) ^ 16'h1021) : (c << 1);
            crc16_step = c;
        end
    endfunction

    // 32-bit data words are serialized little-endian (Re LSB first).
    reg [7:0] next_byte;
    reg [31:0] selected_word;
    reg [10:0] payload_byte_index;
    always @* begin
        next_byte = 0;
        selected_word = 0;
        payload_byte_index = 0;
        case (byte_index)
            11'd0: next_byte = 8'hA5;
            11'd1: next_byte = 8'h5A;
            11'd2: next_byte = PROTOCOL_VERSION;
            11'd3: next_byte = active_sequence[7:0];
            11'd4: next_byte = active_sequence[15:8];
            11'd5: next_byte = PAYLOAD_BYTES[7:0];
            11'd6: next_byte = (PAYLOAD_BYTES >> 8);
            default: begin
                if (byte_index >= 7 && byte_index < CHECKSUM_LO_INDEX) begin
                    payload_byte_index = byte_index - 11'd7;
                    selected_word = frame_words[payload_byte_index[9:2]];
                    case (payload_byte_index[1:0])
                        2'd0: next_byte = selected_word[7:0];
                        2'd1: next_byte = selected_word[15:8];
                        2'd2: next_byte = selected_word[23:16];
                        2'd3: next_byte = selected_word[31:24];
                    endcase
                end else if (byte_index == CHECKSUM_LO_INDEX) begin
                    next_byte = crc[7:0];
                end else if (byte_index == CHECKSUM_HI_INDEX) begin
                    next_byte = crc[15:8];
                end
            end
        endcase
    end

    wire can_capture = !pending && state == S_IDLE;
    wire capture_this_word = (fft_index == 0) ? can_capture : collecting;

    always @(posedge clk) begin
        if (reset) begin
            fft_index       <= 0;
            collecting      <= 0;
            pending         <= 0;
            frame_sequence  <= 0;
            pending_sequence<= 0;
            active_sequence <= 0;
            frames_sent     <= 0;
            frames_dropped  <= 0;
            state           <= S_IDLE;
            byte_index      <= 0;
            crc             <= 16'hFFFF;
            tx_data         <= 0;
            tx_start        <= 0;
        end else begin
            tx_start <= 1'b0;

            // Receive FFT frame: only retain the first half (bins 0..255).
            // Assert tlast after all 512 output handshakes, including the
            // mirrored negative-frequency bins that are not sent to the PC.
            if (fft_tvalid && fft_tready) begin
                if (fft_index == 0)
                    collecting <= can_capture;
                if (fft_index < WORDS_TO_SEND && capture_this_word)
                    frame_words[fft_index[7:0]] <= fft_tdata;

                if (fft_tlast) begin
                    if (fft_index == 9'd511 && capture_this_word) begin
                        pending          <= 1'b1;
                        pending_sequence <= frame_sequence;
                    end else begin
                        frames_dropped <= frames_dropped + 1'b1;
                    end
                    frame_sequence <= frame_sequence + 1'b1;
                    fft_index <= 0;
                    collecting <= 0;
                end else if (fft_index < 9'd511) begin
                    fft_index <= fft_index + 1'b1;
                end
                // For malformed frames >512 samples, saturate until tlast.
            end

            case (state)
                S_IDLE: begin
                    if (pending) begin
                        state           <= S_LOAD;
                        byte_index      <= 0;
                        crc             <= 16'hFFFF;
                        active_sequence <= pending_sequence;
                    end
                end
                S_LOAD: begin
                    tx_data  <= next_byte;
                    tx_start <= 1'b1;
                    state    <= S_WAIT_BUSY;
                end
                S_WAIT_BUSY: begin
                    if (tx_busy)
                        state <= S_WAIT_DONE;
                end
                S_WAIT_DONE: begin
                    if (!tx_busy) begin
                        if (byte_index >= 2 && byte_index < CHECKSUM_LO_INDEX)
                            crc <= crc16_step(crc, tx_data);
                        if (byte_index == TOTAL_BYTES - 1) begin
                            state       <= S_IDLE;
                            pending     <= 1'b0;
                            frames_sent <= frames_sent + 1'b1;
                        end else begin
                            byte_index <= byte_index + 1'b1;
                            state      <= S_LOAD;
                        end
                    end
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
