import numpy as np

FS, N, NBINS, STRIDE = 48_000, 512, 257, 512
NBARS, BINS_PER_BAR = 32, 8

t = np.arange(N) / FS

def fft_frame(x):
    X = np.fft.rfft(x.astype(np.float64)) / N
    re = np.clip(np.round(X.real), -32768, 32767).astype(np.int16)
    im = np.clip(np.round(X.imag), -32768, 32767).astype(np.int16)
    return re, im

def tone_bin(k, a):
    f = k * FS / N
    return np.round(a * 32767 * np.sin(2 * np.pi * f * t)).astype(np.int16)

def mix(tones, noise=0.0):
    x = np.zeros(N, dtype=np.float64)
    for k, a in tones:
        if a > 0:
            x += tone_bin(k, a).astype(np.float64)
    if noise > 0:
        x += noise * 32767 * np.random.default_rng(0).standard_normal(N)
    x = np.clip(np.round(x), -32768, 32767).astype(np.int16)
    return fft_frame(x)

def height(p):
    p = int(p)
    if p == 0:
        return 0
    n = p.bit_length() - 1
    frac = (p >> (n - 3)) & 7 if n >= 3 else (p << (3 - n)) & 7
    return 8 * n + frac

# Sparse partials → strong peaks, many quiet bands between.
# Frame 0: low-end punch (bars ~1–3)
# Frame 1: mid vowel peaks (bars ~6–8)
# Frame 2: high sparkle (bars ~12–15)

frames = [
    mix([(8, 0.95), (17, 0.22), (26, 0.12)], noise=0.002),
    mix([(44, 0.55), (58, 0.92), (72, 0.18), (80, 0.10)], noise=0.002),
    mix([(104, 0.95), (118, 0.35), (132, 0.15)], noise=0.002),
]

with open("frames.mem", "w") as f, \
     open("expected_peaks.mem", "w") as e, \
     open("expected_bars.mem", "w") as b:
    for i, (re, im) in enumerate(frames):
        w = ((im.astype(np.uint32) & 0xFFFF) << 16) | (re.astype(np.uint32) & 0xFFFF)
        for k in range(STRIDE):
            f.write(f"{(w[k] if k < NBINS else 0):08X}\n")

        p = re.astype(np.int64) ** 2 + im.astype(np.int64) ** 2
        e.write(f"{int(np.argmax(p)):03X}\n")

        bar_powers = [p[j * BINS_PER_BAR:(j + 1) * BINS_PER_BAR].max() for j in range(NBARS)]
        bars = [height(int(x)) for x in bar_powers]
        for h in bars:
            b.write(f"{h:02X}\n")

        n_hi = sum(1 for h in bars if h > 100)
        n_lo = sum(1 for h in bars if h < 24)
        print(
            f"frame {i}: peak bin {int(np.argmax(p))}, "
            f"strong (>100): {n_hi}, quiet (<24): {n_lo}, "
            f"peak bar {int(np.argmax(bars))} h={max(bars)}"
        )
