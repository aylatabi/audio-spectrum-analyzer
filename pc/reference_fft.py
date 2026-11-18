"""Numerical FFT reference and packet generator for EC551's 48 kHz/512-point link.

NumPy is a mathematical reference, NOT a bit-accurate AMD FFT C-model.
The 1/512 normalization and int16 rounding approximate a scaled XFFT;
finite fixed-point stage rounding produces small differences.
"""
from __future__ import annotations
import argparse
from pathlib import Path
import sys
import numpy as np
from protocol import BIN_COUNT, encode_frame, pack_word

SAMPLE_RATE = 48_000
N = 512
BIN_HZ = SAMPLE_RATE/N


def pcm_tone(bin_index: int, amplitude: int=16384, phase: float=0) -> np.ndarray:
    return np.rint(amplitude*np.sin(2*np.pi*bin_index*np.arange(N)/N+phase)).astype(np.int16)


def bins_from_pcm(pcm: np.ndarray) -> list[complex]:
    if len(pcm)!=N: raise ValueError('A frame must contain exactly 512 signed samples')
    return list(np.fft.fft(np.asarray(pcm,dtype=float))[:BIN_COUNT]/N)


def packet_from_pcm(pcm: np.ndarray, sequence: int=0) -> bytes:
    words=[]
    for val in bins_from_pcm(pcm):
        re = max(-32768,min(32767,round(val.real)))
        im = max(-32768,min(32767,round(val.imag)))
        words.append(pack_word(re, im))
    return encode_frame(sequence, words)


def main():
    p=argparse.ArgumentParser(description='Generate numerical PCM/FFT/UART test vectors')
    p.add_argument('--bin',type=int,default=10)
    p.add_argument('--amplitude',type=int,default=16384)
    p.add_argument('--out',type=Path,default=Path('test_vectors'))
    args=p.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    pcm=pcm_tone(args.bin,args.amplitude)
    (args.out/'pcm_512_signed16.mem').write_text(''.join(f'{int(v)&0xFFFF:04x}\n' for v in pcm))
    (args.out/'reference_packet.bin').write_bytes(packet_from_pcm(pcm))
    (args.out/'reference_bins.csv').write_text('bin,hz,real,imag,magnitude\n' + ''.join(
        f'{i},{i*BIN_HZ:.2f},{v.real:.6f},{v.imag:.6f},{abs(v):.6f}\n'
        for i,v in enumerate(bins_from_pcm(pcm))))
    print(f'Generated bin {args.bin}, {args.bin*BIN_HZ:.2f}Hz; see {args.out}')

if __name__=='__main__': main()
