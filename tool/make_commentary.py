"""Records the commentary with Kokoro, a free (Apache 2.0) voice model.

Reads the lines from lib/core/commentary.dart. Needs ffmpeg, and Python 3.13
or older with `pip install kokoro-onnx soundfile`. Download kokoro-v1.0.onnx
and voices-v1.0.bin from the model-files-v1.0 release of
github.com/thewh1teagle/kokoro-onnx, then run:

    python tool/make_commentary.py kokoro-v1.0.onnx voices-v1.0.bin
"""
import pathlib
import re
import subprocess
import sys
import tempfile

import soundfile
from kokoro_onnx import Kokoro

VOICE = "af_heart"
SPEED = 1.0
ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = pathlib.Path(sys.argv[3]) if len(sys.argv) > 3 else ROOT / "assets/audio/voice"
LINE = re.compile(r"CommentaryLine\(\s*'(\w+)',\s*'([^']+)',?\s*\)")
TRIM = "silenceremove=start_periods=1:start_threshold=-45dB"
FILTERS = f"{TRIM},areverse,{TRIM},areverse,loudnorm=I=-14:TP=-1.5"

kokoro = Kokoro(sys.argv[1], sys.argv[2])
OUT.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory() as folder:
    raw = f"{folder}/raw.wav"
    for name, text in LINE.findall((ROOT / "lib/core/commentary.dart").read_text()):
        samples, rate = kokoro.create(text, voice=VOICE, speed=SPEED, lang="en-us")
        soundfile.write(raw, samples, rate)
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", raw, "-af", FILTERS,
             "-ar", "24000", "-ac", "1", "-b:a", "64k", str(OUT / f"{name}.mp3")],
            check=True,
        )
        print(f"{name}: {len(samples) / rate:.2f}s before trimming")
