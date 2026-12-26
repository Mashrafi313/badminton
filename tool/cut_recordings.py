"""Cuts the recorded sound effects into assets/audio. Needs numpy and ffmpeg.

Run: python3 tool/cut_recordings.py [folder to keep the downloads in]

Every recording is from freesound.org and is CC0 (public domain):
  324244 Badminton, PerMagnusLindborg
  418533 Badminton hit, 14FPanskaBubik_Lukas
  651857 Badminton swish, Blodeson
  411056 Gym sounds and fast footsteps, Hjkloom11
  376823 Squeaky shoe, BeeProductive
  187343 Rubber shoe squeak, baidonovan
  792298 Small crowd applause indoor, hz37
  264377 Small crowd cheering, HowardV
  264376 Small crowd gasp shock surprise, HowardV
  506454 Sports hall ambience, Kinoton
  218318 Referee whistle blow, gymnasium, SpliceSound
"""
import subprocess
import sys
import tempfile
import urllib.request
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
CACHE = Path(sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp())
AUTHORS = {
    324244: 4157407, 418533: 8333239, 651857: 12733119, 411056: 7963338,
    376823: 4298084, 187343: 3297044, 792298: 123355, 264377: 1654262,
    264376: 1654262, 506454: 2247456, 218318: 1480854,
}


def load(sound):
    file = CACHE / f"{sound}.mp3"
    if not file.exists():
        url = f"https://cdn.freesound.org/previews/{sound // 1000}/{sound}_{AUTHORS[sound]}-hq.mp3"
        request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        file.write_bytes(urllib.request.urlopen(request, timeout=60).read())
    command = ["ffmpeg", "-v", "error", "-i", str(file), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"]
    return np.frombuffer(subprocess.run(command, capture_output=True, check=True).stdout, np.float32)


def cut(sound, start, seconds, fade_in=0.002, fade_out=0.04):
    clip = load(sound)[int(start * RATE):int((start + seconds) * RATE)].astype(float)
    x = np.arange(len(clip)) / RATE
    return clip * np.minimum(1, x / fade_in) * np.minimum(1, (x[-1] - x) / fade_out)


def from_attack(sound, near, seconds, **fades):
    """Starts right at the hit, so that the sound isn't late."""
    window = load(sound)[int((near - 0.03) * RATE):int((near + 0.06) * RATE)]
    first = np.argmax(np.abs(window) > np.abs(window).max() * 0.2) / RATE
    return cut(sound, near - 0.03 + first - 0.002, seconds, **fades)


def band(data, low, high):
    spectrum = np.fft.rfft(data)
    freqs = np.fft.rfftfreq(len(data), 1 / RATE)
    gain = 1 / np.sqrt(1 + (low / np.maximum(freqs, 1)) ** 4) / np.sqrt(1 + (freqs / high) ** 4)
    return np.fft.irfft(spectrum * gain, len(data))


def pitched(data, factor):
    return np.interp(np.arange(0, len(data) - 1, factor), np.arange(len(data)), data)


def mix(*parts):
    out = np.zeros(max(len(p) for p, _ in parts))
    for part, volume in parts:
        out[:len(part)] += part / np.abs(part).max() * volume
    return out


def room(data, seconds=0.3, amount=0.2):
    """The echo of a sports hall."""
    x = np.arange(int(RATE * seconds)) / RATE
    tail = np.random.default_rng(3).standard_normal(len(x)) * np.exp(-x * 5 / seconds)
    size = len(data) + len(tail)
    echo = np.fft.irfft(np.fft.rfft(data, size) * np.fft.rfft(band(tail, 200, 5000), size), size)
    return mix((data, 1), (echo, amount))


def loop(data, seconds=1.5):
    """Blends the end into the start, so that it repeats without a click."""
    n = int(RATE * seconds)
    blend = np.sqrt(np.linspace(0, 1, n))
    head = data[:n] * blend + data[-n:] * blend[::-1]
    return np.concatenate([head, data[n:-n]])


def save(name, data, peak):
    data = data / np.abs(data).max() * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((data * 32767).astype("<i2").tobytes())


def main():
    string = from_attack(418533, 0.72, 0.16)
    crisp = from_attack(324244, 0.12, 0.16)
    save("hit_1", room(string), 0.7)
    save("hit_2", room(pitched(crisp, 0.88)), 0.7)
    save("hit_3", room(mix((pitched(string, 1.1), 1), (crisp, 0.4))), 0.7)

    x = np.arange(int(RATE * 0.12)) / RATE
    thump = np.sin(2 * np.pi * (110 * x + 5 * (1 - np.exp(-x * 40)))) * np.exp(-x * 38)
    for i, pitch in enumerate([0.72, 0.8], 1):
        crack = np.tanh(pitched(string, pitch) / np.abs(string).max() * 3)
        save(f"smash_{i}", room(mix((crack, 1), (pitched(crisp, 0.7), 0.6), (thump, 0.7)), 0.45, 0.3), 0.95)

    for i, near in enumerate([1.81, 4.75, 11.96], 1):
        save(f"swing_{i}", cut(651857, near - 0.05, 0.22, 0.03, 0.08), 0.3)
    for i, near in enumerate([4.94, 6.58, 10.15, 15.46], 1):
        save(f"step_{i}", band(from_attack(411056, near, 0.12), 60, 2600), 0.35)
    for i, (sound, near, seconds) in enumerate([(376823, 39.66, 0.2), (376823, 20.10, 0.2), (187343, 0.09, 0.14)], 1):
        save(f"squeak_{i}", band(cut(sound, near - 0.01, seconds, 0.01, 0.05), 700, 9000), 0.3)

    save("applause", cut(792298, 0.3, 4.2, 0.15, 2), 0.6)
    save("cheer", mix((cut(264377, 1, 3.4, 0.12, 1.8), 1), (cut(792298, 1, 3.4, 0.3, 1.8), 0.6)), 0.65)
    save("gasp", cut(264376, 0.05, 1.7, 0.08, 0.9), 0.45)
    save("whistle", cut(218318, *WHISTLE, 0.01, 0.15), 0.4)
    save("crowd", loop(cut(506454, 20, 13.5, 0.001, 0.001)), 0.5)


# Start and length of the first blow.
WHISTLE = (0.08, 0.58)

if __name__ == "__main__":
    main()
