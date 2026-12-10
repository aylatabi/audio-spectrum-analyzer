import numpy as np
import matplotlib.pyplot as plt

# CIC parameters
fs_in = 2400000
R = 50
N = 3
M = 1

# Frequency range: 100 Hz to 30 kHz
frequencies = np.linspace(100, 30000, 10000)

# CIC frequency response (linear magnitude)
numerator = np.sin(np.pi * frequencies * R * M / fs_in)
denominator = R * M * np.sin(np.pi * frequencies / fs_in)

cic_response = np.abs(numerator / denominator) ** N

# Estimated microphone frequency response from datasheet (dB)
mic_freq = np.array([100, 200, 500, 1000, 5000, 8000, 10000, 15000, 20000])
mic_db = np.array([-2, -1, 0, 0, 0, -0.2, -1, -2.5, -3.5])

# Convert microphone gain to linear magnitude
mic_gain = 10 ** (mic_db / 20)

# Interpolate microphone response only within known range
mic_response = np.interp(frequencies, mic_freq, mic_gain)
mic_response[frequencies > 20000] = np.nan

# Combined microphone + CIC response
combined_response = mic_response * cic_response

# Plot
plt.figure(figsize=(10, 5))

plt.plot(frequencies / 1000, mic_response, label="Microphone")
plt.plot(frequencies / 1000, cic_response, label="CIC")
plt.plot(frequencies / 1000, combined_response, label="Combined")

plt.axvline(24, color="gray", linestyle="--", label="Nyquist (24 kHz)")

plt.xlabel("Frequency (kHz)")
plt.ylabel("Magnitude (linear gain)")
plt.title("Microphone and CIC Frequency Responses")
plt.legend()
plt.grid(True)
plt.show()