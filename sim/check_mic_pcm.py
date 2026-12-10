"""Check tb_mic_pcm_source output: PCM rate ~48 kHz and the tone in the right FFT bin.

Usage: python sim/check_mic_pcm.py rtl/mic_pcm_out.txt [expected_bin]
"""
import sys
import numpy as np

path = sys.argv[1]
exp_bin = int(sys.argv[2]) if len(sys.argv) > 2 else 10

data = np.loadtxt(path)
t_ns, x = data[:, 0], data[:, 1]
rate = 1e9 / np.median(np.diff(t_ns))
frame = x[-512:]                       # last 512 samples (FIR fully settled)
spec = np.abs(np.fft.rfft(frame - frame.mean()))
peak = int(np.argmax(spec[1:]) + 1)

print(f"samples={len(x)}  rate={rate:.1f} Hz  peak bin={peak} ({peak * 48000 / 512:.2f} Hz)")
print(f"pcm min/max={int(frame.min())}/{int(frame.max())}  peak/next={spec[peak] / np.partition(spec[1:], -2)[-2]:.1f}x")
ok = abs(rate - 48000) < 50 and peak == exp_bin
print("PASS" if ok else "FAIL")
sys.exit(0 if ok else 1)
