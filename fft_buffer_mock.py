import numpy as np
import matplotlib.pyplot as plt

# ---- Same setup as the test frame generator ----
FS, N = 48_000, 2048
t = np.arange(N) / FS
x = np.round(0.5 * 32767 * np.sin(2 * np.pi * 1000 * t)).astype(np.int16)

X = np.fft.rfft(x.astype(np.float64)) / N
re = np.clip(np.round(X.real), -32768, 32767).astype(np.int16)
im = np.clip(np.round(X.imag), -32768, 32767).astype(np.int16)

# ---- The two lines you asked about ----
power = re.astype(np.int64) ** 2 + im.astype(np.int64) ** 2
peak_bin = int(np.argmax(power))

# ---- Plot: zoom in around the peak ----
lo, hi = peak_bin - 12, peak_bin + 13
bins = np.arange(lo, hi)
colors = ["tab:orange" if k == peak_bin else "tab:blue" for k in bins]

fig, (ax1, ax2, ax3) = plt.subplots(3, 1, figsize=(10, 9), sharex=True)

# 1. What's stored in the buffer: signed Re and Im
w = 0.4
ax1.bar(bins - w / 2, re[lo:hi], width=w, label="Re", color="tab:blue")
ax1.bar(bins + w / 2, im[lo:hi], width=w, label="Im", color="tab:gray")
ax1.axhline(0, color="black", linewidth=0.8)
ax1.set_title("1. Buffer contents: Re and Im (signed int16, can be negative)")
ax1.legend()

# 2. Power = Re^2 + Im^2 (always positive)
ax2.bar(bins, power[lo:hi], color=colors)
ax2.set_title("2. Power = Re² + Im² (always positive)")
ax2.annotate(f"peak_bin = {peak_bin}\npower = {power[peak_bin]:,}",
             xy=(peak_bin, power[peak_bin]),
             xytext=(peak_bin + 3, power[peak_bin] * 0.8),
             arrowprops=dict(arrowstyle="->"))

# 3. Same power in dB (what the display bars use)
db = 10 * np.log10(power[lo:hi] + 1)   # +1 avoids log(0) for silent bins
ax3.bar(bins, db, color=colors)
ax3.set_title("3. Power in dB = 10·log10(power + 1) (squashes big and small together)")
ax3.set_xlabel("bin k  (each bin = 23.4 Hz)")
ax3.set_xticks(bins[::2])

plt.tight_layout()
plt.savefig("power_plot.png", dpi=120)
plt.show()

print(f"peak_bin = {peak_bin} (~{peak_bin * FS / N:.0f} Hz)")
print(f"Re = {re[peak_bin]}, Im = {im[peak_bin]}, power = {power[peak_bin]:,}")