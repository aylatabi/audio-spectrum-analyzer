"""Version 1 FFT-to-PC wire protocol, compatible with rtl/fft_uart_bridge.sv.

Every UART byte is transferred 8-N-1, LSB first. The payload holds 256 FFT
bins, indexed 0..255. Each word packs int16 Re in bits 15..0 and int16 Im
in bits 31..16. Words and header integers are transmitted little-endian.
"""
from __future__ import annotations

from dataclasses import dataclass
import struct
from typing import Iterable

SYNC = b"\xa5\x5a"
VERSION = 1
BIN_COUNT = 256
PAYLOAD_SIZE = BIN_COUNT * 4
HEADER_SIZE = 7   # sync (2), version (1), sequence (2), payload length (2)
PACKET_SIZE = HEADER_SIZE + PAYLOAD_SIZE + 2  # CRC16 (2)


@dataclass(frozen=True)
class FFTFrame:
    sequence: int
    words: tuple[int, ...]

    def complex_bins(self) -> list[complex]:
        return [complex(*unpack_word(w)) for w in self.words]


def crc16_ccitt(data: bytes, initial: int = 0xFFFF) -> int:
    """CRC-16/CCITT-FALSE: poly 0x1021, init 0xFFFF, no reflection, xorout 0."""
    crc = initial
    for byte in data:
        crc ^= byte << 8
        for _ in range(8):
            crc = ((crc << 1) ^ (0x1021 if crc & 0x8000 else 0)) & 0xFFFF
    return crc


def pack_word(real: int, imag: int) -> int:
    if not (-32768 <= real <= 32767 and -32768 <= imag <= 32767):
        raise ValueError("real and imaginary components must be signed int16")
    return ((imag & 0xFFFF) << 16) | (real & 0xFFFF)


def unpack_word(word: int) -> tuple[int, int]:
    return struct.unpack("<hh", struct.pack("<I", word))


def encode_frame(sequence: int, words: Iterable[int]) -> bytes:
    data = tuple(words)
    if len(data) != BIN_COUNT:
        raise ValueError(f"Need {BIN_COUNT} words, received {len(data)}")
    if not 0 <= sequence <= 0xFFFF:
        raise ValueError("Sequence number must fit uint16")
    payload = struct.pack("<" + "I" * BIN_COUNT, *data)
    header = SYNC + struct.pack("<BHH", VERSION, sequence, PAYLOAD_SIZE)
    checksum = crc16_ccitt(header[2:] + payload)
    return header + payload + struct.pack("<H", checksum)


class FrameParser:
    """Streaming parser: accepts arbitrary chunks and resynchronizes after errors."""

    def __init__(self) -> None:
        self._buffer = bytearray()
        self.bad_crc = 0
        self.bad_header = 0
        self.discarded_bytes = 0
        self.frames_received = 0

    def feed(self, incoming: bytes) -> list[FFTFrame]:
        self._buffer.extend(incoming)
        frames: list[FFTFrame] = []
        while True:
            start = self._buffer.find(SYNC)
            if start < 0:
                # Preserve an incomplete sync pattern at the end of the stream.
                keep = 1 if self._buffer.endswith(SYNC[:1]) else 0
                self.discarded_bytes += len(self._buffer) - keep
                del self._buffer[:len(self._buffer) - keep]
                break
            if start:
                self.discarded_bytes += start
                del self._buffer[:start]
            if len(self._buffer) < HEADER_SIZE:
                break
            version, seq, payload_len = struct.unpack_from("<BHH", self._buffer, 2)
            if version != VERSION or payload_len != PAYLOAD_SIZE:
                self.bad_header += 1
                self.discarded_bytes += 1
                del self._buffer[0]
                continue
            if len(self._buffer) < PACKET_SIZE:
                break
            actual_crc = struct.unpack_from("<H", self._buffer, PACKET_SIZE - 2)[0]
            expected_crc = crc16_ccitt(self._buffer[2:PACKET_SIZE - 2])
            if actual_crc != expected_crc:
                self.bad_crc += 1
                self.discarded_bytes += 1
                del self._buffer[0]
                continue
            words = struct.unpack_from("<" + "I" * BIN_COUNT, self._buffer, HEADER_SIZE)
            frames.append(FFTFrame(seq, words))
            self.frames_received += 1
            del self._buffer[:PACKET_SIZE]
        return frames
