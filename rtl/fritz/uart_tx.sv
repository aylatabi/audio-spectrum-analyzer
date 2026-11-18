// Synthesizable 8N1 UART transmitter. CLOCK_HZ / BAUD must be close to integer.
// Drives an external 3.3-V UART TX pin through the board's XDC constraint.
module uart_tx #(
    parameter integer CLOCK_HZ = 100_000_000,
    parameter integer BAUD = 2_000_000
) (
    input  wire       clk,
    input  wire       reset,
    input  wire       start,
    input  wire [7:0] data,
    output reg        tx,
    output reg        busy
);
    localparam integer TICKS_PER_BIT = (CLOCK_HZ + BAUD / 2) / BAUD;
    localparam integer COUNTER_W = $clog2(TICKS_PER_BIT + 1);
    reg [COUNTER_W-1:0] ticks;
    reg [3:0] bit_number;
    reg [7:0] shifter;

    initial begin
        if (TICKS_PER_BIT < 2)
            $error("Clock rate must be at least 2x UART baud rate");
    end

    always @(posedge clk) begin
        if (reset) begin
            tx         <= 1'b1;
            busy       <= 1'b0;
            ticks      <= 0;
            bit_number <= 0;
            shifter    <= 0;
        end else if (!busy) begin
            tx <= 1'b1;
            if (start) begin
                busy       <= 1'b1;
                tx         <= 1'b0; // start bit
                ticks      <= TICKS_PER_BIT - 1;
                bit_number <= 0;
                shifter    <= data;
            end
        end else if (ticks != 0) begin
            ticks <= ticks - 1'b1;
        end else begin
            ticks <= TICKS_PER_BIT - 1;
            if (bit_number < 8) begin
                tx         <= shifter[bit_number];
                bit_number <= bit_number + 1'b1;
            end else if (bit_number == 8) begin
                tx         <= 1'b1; // stop bit
                bit_number <= 9;
            end else begin
                tx   <= 1'b1;
                busy <= 1'b0;
            end
        end
    end
endmodule
