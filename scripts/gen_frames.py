import numpy as np
FS, N, NBINS, STRIDE = 48_000, 2048, 1025, 2048
t = np.arange(N) / FS
def fft_frame(x):
    X = np.fft.rfft(x.astype(np.float64)) / N
    re = np.clip(np.round(X.real), -32768, 32767).astype(np.int16)
    im = np.clip(np.round(X.imag), -32768, 32767).astype(np.int16)
    return re, im
tone = lambda f, a: np.round(a*32767*np.sin(2*np.pi*f*t)).astype(np.int16)
frames = [
    (np.zeros(NBINS, np.int16), np.zeros(NBINS, np.int16)),   # 0: silence
    fft_frame(tone(43*FS/N, 0.5)),                             # 1: tone on bin 43
    fft_frame(tone(128*FS/N, 0.5)),                            # 2: tone on bin 128
]
with open("frames.mem", "w") as f, open("expected_peaks.mem", "w") as e:
    for re, im in frames:
        w = ((im.astype(np.uint32) & 0xFFFF) << 16) | (re.astype(np.uint32) & 0xFFFF)
        for k in range(STRIDE):
            f.write(f"{(w[k] if k < NBINS else 0):08X}\n")   # pad to 2048 slots
        p = re.astype(np.int64)**2 + im.astype(np.int64)**2
        e.write(f"{int(np.argmax(p)):03X}\n")
        print("frame peak", int(np.argmax(p)))
