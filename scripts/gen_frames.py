"""
Generate mock FFT frames for VGA / sim (512-pt @ 48 kHz, 257 bins, 32 bars).

NFRAMES steps through a slow animation: ~22 tonal partials with moving
amplitudes plus a sweeping dominant peak — good for attack/release on the board.
"""
from __future__ import annotations

import math
from pathlib import Path

import numpy as np

NFRAMES = 24
FS, N, NBINS, STRIDE = 48_000, 512, 257, 512
NBARS, BINS_PER_BAR = 32, 8

# One FFT bin near the middle of each of the first 22 bars (20+ active bands).
PARTIAL_BARS = list(range(2, 24))
PARTIAL_BINS = [b * BINS_PER_BAR + 4 for b in PARTIAL_BARS]

SCRIPT_DIR = Path(__file__).resolve().parent
REPO = SCRIPT_DIR.parent
OUT_DIRS = [
    SCRIPT_DIR,
    REPO / "board_test",
    REPO / "sim" / "mocks",
]

t = np.arange(N) / FS


def fft_frame(x: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    X = np.fft.rfft(x.astype(np.float64)) / N
    re = np.clip(np.round(X.real), -32768, 32767).astype(np.int16)
    im = np.clip(np.round(X.imag), -32768, 32767).astype(np.int16)
    return re, im


def tone_bin(k: int, a: float) -> np.ndarray:
    f = k * FS / N
    return np.round(a * 32767 * np.sin(2 * np.pi * f * t)).astype(np.int16)


def mix(tones: list[tuple[int, float]], noise: float = 0.0) -> tuple[np.ndarray, np.ndarray]:
    x = np.zeros(N, dtype=np.float64)
    for k, a in tones:
        if a > 0:
            x += tone_bin(k, a).astype(np.float64)
    if noise > 0:
        x += noise * 32767 * np.random.default_rng(42).standard_normal(N)
    x = np.clip(np.round(x), -32768, 32767).astype(np.int16)
    return fft_frame(x)


def height(p: int) -> int:
    p = int(p)
    if p == 0:
        return 0
    n = p.bit_length() - 1
    frac = (p >> (n - 3)) & 7 if n >= 3 else (p << (3 - n)) & 7
    return 8 * n + frac


def frame_tones(i: int) -> list[tuple[int, float]]:
    """Build sparse multi-tone spectrum for animation frame i."""
    tones: list[tuple[int, float]] = []
    phase = 2 * math.pi * i / NFRAMES

    for j, (bar, k) in enumerate(zip(PARTIAL_BARS, PARTIAL_BINS)):
        wave = 0.5 + 0.5 * math.sin(phase + j * 0.55)
        amp = 0.06 + 0.38 * wave
        tones.append((k, amp))

    sweep_bar = 2 + (i * 3) % 26
    sweep_bin = sweep_bar * BINS_PER_BAR + 4
    swell = 0.55 + 0.40 * math.sin(phase * 2)
    tones.append((sweep_bin, 0.85 * swell))

    # Gentle overall pump so many bands rise/fall together every few frames.
    pump = 0.08 + 0.06 * math.sin(phase * 3)
    for k in (PARTIAL_BINS[0], PARTIAL_BINS[len(PARTIAL_BINS) // 2], PARTIAL_BINS[-1]):
        tones.append((k, pump))

    return tones


def write_mem_files(frames: list[tuple[np.ndarray, np.ndarray]]) -> None:
    peaks_lines: list[str] = []
    bars_lines: list[str] = []
    frame_lines: list[str] = []

    for i, (re, im) in enumerate(frames):
        w = ((im.astype(np.uint32) & 0xFFFF) << 16) | (re.astype(np.uint32) & 0xFFFF)
        for k in range(STRIDE):
            frame_lines.append(f"{(w[k] if k < NBINS else 0):08X}\n")

        p = re.astype(np.int64) ** 2 + im.astype(np.int64) ** 2
        p[0] = 0  # bin 0 is DC; spectrum_processor ignores it
        peaks_lines.append(f"{int(np.argmax(p)):03X}\n")

        bar_powers = [p[j * BINS_PER_BAR : (j + 1) * BINS_PER_BAR].max() for j in range(NBARS)]
        bars = [height(int(x)) for x in bar_powers]
        for h in bars:
            bars_lines.append(f"{h:02X}\n")

        n_hi = sum(1 for h in bars if h > 80)
        print(
            f"frame {i:2d}/{NFRAMES - 1}: peak bin {int(np.argmax(p)):3d}, "
            f"sweep bar {2 + (i * 3) % 26}, strong (>80): {n_hi}, "
            f"peak bar {int(np.argmax(bars)):2d} h={max(bars)}"
        )

    for d in OUT_DIRS:
        d.mkdir(parents=True, exist_ok=True)
        (d / "frames.mem").write_text("".join(frame_lines), encoding="ascii")
        (d / "expected_peaks.mem").write_text("".join(peaks_lines), encoding="ascii")
        (d / "expected_bars.mem").write_text("".join(bars_lines), encoding="ascii")
        print(f"wrote {d / 'frames.mem'} ({NFRAMES} x {STRIDE} words)")


def main() -> None:
    frames = [mix(frame_tones(i), noise=0.0015) for i in range(NFRAMES)]
    write_mem_files(frames)
    print(f"NFRAMES={NFRAMES} — set fft_buffer_mock / vga_top / tb localparam to match")


if __name__ == "__main__":
    main()
