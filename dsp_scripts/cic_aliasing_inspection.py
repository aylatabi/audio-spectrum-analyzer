import numpy as np
import matplotlib.pyplot as plt

fs_in = 2400000
f_signal = 30000
duration = 0.01
decimation_factor = 50
gain = 125000

time = np.arange(0, duration, 1/fs_in)
test_signal = np.sin(2 * np.pi * f_signal * time)

integrator1 = np.cumsum(test_signal)
integrator2 = np.cumsum(integrator1)
integrator3 = np.cumsum(integrator2)


decimated_signal = integrator3[::decimation_factor]

comb1 = np.diff(decimated_signal, prepend = 0)
comb2 = np.diff(comb1, prepend = 0)
comb3 = np.diff(comb2, prepend = 0)


cic_out = comb3 / 125000


fft_out = np.fft.rfft(cic_out)
fft_freqs = np.fft.rfftfreq(len(cic_out), d=1/48000)

fft_magnitude = 2 * np.abs(fft_out) / len(cic_out)

plt.plot(fft_freqs, fft_magnitude)
plt.xlabel("Frequency (Hz)")
plt.ylabel("FFT Magnitude")
plt.title("CIC Output Frequency Spectrum")
plt.grid(True)
plt.show()