"""Synthesises every sound effect into assets/audio. Run: python3 tool/make_sounds.py"""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(n, low, high):
    spectrum = np.fft.rfft(rng.standard_normal(n))
    freqs = np.fft.rfftfreq(n, 1 / RATE)
    spectrum[(freqs < low) | (freqs > high)] = 0
    out = np.fft.irfft(spectrum, n)
    return out / np.abs(out).max()


def sweep(start, end, seconds, decay):
    x = t(seconds)
    freq = end + (start - end) * np.exp(-x * decay)
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE)


def tones(notes, step, length, decay=7):
    out = np.zeros(int(RATE * (step * len(notes) + length)))
    x = t(length)
    for i, f in enumerate(notes):
        wave_ = np.sin(2 * np.pi * f * x) + 0.35 * np.sin(4 * np.pi * f * x)
        start = int(RATE * step * i)
        out[start:start + len(x)] += wave_ * np.exp(-x * decay) * np.minimum(1, x * 300)
    return out


def hit(seconds, pitch, decay, air):
    x = t(seconds)
    string = sweep(pitch * 1.6, pitch, seconds, 60) * np.exp(-x * decay)
    ping = np.sin(2 * np.pi * pitch * 3.1 * x) * np.exp(-x * decay * 1.6) * 0.4
    return string + ping + noise(len(x), 900, 9000) * np.exp(-x * decay * 2) * air


def cheer(seconds):
    x = t(seconds)
    swell = np.minimum(1, x * 6) * np.exp(-np.maximum(0, x - 0.5) * 2.4)
    crowd = noise(len(x), 350, 2600)
    wobble = 1 + 0.25 * np.sin(2 * np.pi * 7 * x) * np.sin(2 * np.pi * 2.3 * x)
    claps = np.zeros(len(x))
    for start in rng.integers(0, int(len(x) * 0.7), 90):
        n = min(700, len(x) - start)
        claps[start:start + n] += rng.standard_normal(n) * np.exp(-np.arange(n) / 90) * 0.35
    return (crowd * wobble + claps * 0.6) * swell


def whistle():
    x = t(0.4)
    trill = np.sin(2 * np.pi * (2600 * x + 3 * np.sin(2 * np.pi * 32 * x)))
    return trill * np.minimum(1, x * 60) * np.minimum(1, (0.4 - x) * 25)


def save(name, data, peak):
    data = data / np.abs(data).max() * peak
    data[-200:] *= np.linspace(1, 0, 200)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((data * 32767).astype("<i2").tobytes())


OUT.mkdir(parents=True, exist_ok=True)
save("hit", hit(0.16, 520, 38, 0.7), 0.6)
save("smash", hit(0.3, 260, 20, 1.4), 0.95)
save("super", hit(0.6, 150, 9, 1.8) + sweep(900, 60, 0.6, 9) * np.exp(-t(0.6) * 6) * 0.8, 0.98)
save("swing", noise(int(RATE * 0.16), 700, 3500) * np.sin(np.pi * t(0.16) / 0.16) ** 2, 0.22)
save("net", sweep(240, 90, 0.2, 30) * np.exp(-t(0.2) * 22) + noise(int(RATE * 0.2), 200, 1800) * np.exp(-t(0.2) * 30) * 0.5, 0.5)
save("perfect", tones([1319, 1976], 0.06, 0.28, 12), 0.35)
save("point", tones([784, 1047], 0.09, 0.3, 9), 0.4)
save("lose_point", tones([392, 311], 0.11, 0.3, 9), 0.35)
save("cheer", cheer(1.7), 0.5)
save("whistle", whistle(), 0.3)
save("click", tones([880], 0, 0.07, 55), 0.3)
save("win", tones([523, 659, 784, 1047, 784, 1047], 0.13, 0.6, 5), 0.55)
save("lose", tones([440, 392, 349, 294], 0.18, 0.6, 5), 0.45)
