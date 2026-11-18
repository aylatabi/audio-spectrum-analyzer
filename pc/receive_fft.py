"""Receive FPGA FFT packets and optionally display a live 32-band spectrum.

Examples:
  python pc/receive_fft.py --demo --plot
  python pc/receive_fft.py --port COM5 --baud 2000000 --plot
  python pc/receive_fft.py --file sim_uart_frame.bin
"""
import argparse
import math
from pathlib import Path
import random
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parent))
from protocol import BIN_COUNT, FFTFrame, FrameParser, encode_frame, pack_word, unpack_word


def peak(frame: FFTFrame) -> tuple[int, float, float]:
    magnitudes = [math.hypot(*unpack_word(word)) for word in frame.words]
    index = max(range(BIN_COUNT), key=magnitudes.__getitem__)
    return index, index * 48000 / 512, magnitudes[index]


def band_levels(frame: FFTFrame) -> list[float]:
    """Demonstration band metric (max magnitude per 8 bins, in dBFS).

    Ayla can replace this with her own power/logarithmic band model.
    """
    mag = [math.hypot(*unpack_word(word)) for word in frame.words]
    return [20 * math.log10(max(1.0, max(mag[i * 8:(i + 1) * 8])) / 32768)
            for i in range(32)]


def make_demo_frame(sequence: int, bin_index: int = 10) -> bytes:
    words = [0] * BIN_COUNT
    words[bin_index] = pack_word(0, -8192)
    return encode_frame(sequence & 0xFFFF, words)


def main() -> None:
    ap = argparse.ArgumentParser()
    source = ap.add_mutually_exclusive_group(required=True)
    source.add_argument("--demo", action="store_true", help="Create mock FFT frames without hardware")
    source.add_argument("--port", type=str, help="Serial port, e.g. COM5 or /dev/ttyUSB0")
    source.add_argument("--file", type=Path, help="Parse captured raw wire bytes")
    ap.add_argument("--baud", type=int, default=2_000_000)
    ap.add_argument("--plot", action="store_true", help="Show 32 moving spectrum bands")
    ap.add_argument("--max-frames", type=int, default=0, help="Stop after N decoded frames (0=unlimited)")
    args = ap.parse_args()

    parser = FrameParser()
    fig = ax = bars = None
    if args.plot:
        import matplotlib.pyplot as plt
        plt.ion()
        fig, ax = plt.subplots()
        bars = ax.bar(range(32), [-80.0] * 32)
        ax.set_ylim(-85, 0)
        ax.set_xlabel("Band (8 FFT bins per band)")
        ax.set_ylabel("Peak magnitude (dBFS)")
        ax.set_title("FFT from FPGA")
        plt.show(block=False)

    last_sequence = None
    missed = 0
    start = time.monotonic()
    count = 0

    def display_frames(frames: list[FFTFrame]) -> None:
        nonlocal last_sequence, missed, count
        for f in frames:
            if last_sequence is not None:
                missed += (f.sequence - last_sequence - 1) & 0xFFFF
            last_sequence = f.sequence
            count += 1
            k, hz, magnitude = peak(f)
            if count <= 3 or count % 20 == 0:
                print(f"frame={f.sequence:5d} peak_bin={k:3d} peak_Hz={hz:7.1f} "
                      f"magnitude={magnitude:9.1f} missed={missed} CRC_errors={parser.bad_crc}")
            if bars is not None:
                import matplotlib.pyplot as plt
                for bar, level in zip(bars, band_levels(f)):
                    bar.set_height(level + 85)
                    bar.set_y(-85)
                fig.canvas.draw_idle()
                plt.pause(0.001)

    if args.demo:
        # Deliberately split the packets into uneven chunks to exercise framing.
        rng = random.Random(7)
        while args.max_frames == 0 or count < args.max_frames:
            packet = make_demo_frame(count, bin_index=10 + (count // 20) % 20)
            cursor = 0
            while cursor < len(packet):
                size = rng.randint(1, 200)
                display_frames(parser.feed(packet[cursor:cursor + size]))
                cursor += size
            time.sleep(0.05)
    elif args.file:
        with args.file.open("rb") as f:
            while chunk := f.read(4096):
                display_frames(parser.feed(chunk))
    else:
        try:
            import serial
        except ImportError:
            sys.exit("pyserial is required. Install with: pip install pyserial matplotlib")
        with serial.Serial(args.port, baudrate=args.baud, timeout=0.25) as port:
            print(f"Listening on {port.port} at {args.baud} baud (8N1)")
            try:
                while args.max_frames == 0 or count < args.max_frames:
                    display_frames(parser.feed(port.read(4096)))
            except KeyboardInterrupt:
                pass
    duration = time.monotonic() - start
    print(f"Decoded {count} frame(s) in {duration:.2f}s; missed={missed}, "
          f"CRC errors={parser.bad_crc}, bad headers={parser.bad_header}")


if __name__ == "__main__":
    main()
