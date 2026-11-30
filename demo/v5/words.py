"""Word timings of the narration, for assemble.py's anchors: each clip that
assemble.py trimmed and levelled (<out>/voice/NN.wav), transcribed with
faster-whisper (pip install faster-whisper), as <out>/voice/NN.words.json.

    python demo/v5/words.py <out>
"""
import json
import pathlib
import subprocess
import sys

import imageio_ffmpeg
import numpy as np
from faster_whisper import WhisperModel

JARGON = ("targets, targetsboard, Claude, the Claude plugin, nycflights13, Quarto, heatmap, "
          "rebuilds, rebuild, dep_dealy, dealy, delay, typo, airlines, months, run all.")

model = WhisperModel("small.en", device="cpu", compute_type="int8")
for wav in sorted(pathlib.Path(sys.argv[1], "voice").glob("0*.wav")):
    pcm = subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-loglevel", "error", "-i", str(wav),
                          "-f", "s16le", "-ac", "1", "-ar", "16000", "-"], capture_output=True, check=True).stdout
    audio = np.frombuffer(pcm, np.int16).astype(np.float32) / 32768
    segments, _ = model.transcribe(audio, word_timestamps=True, language="en", initial_prompt=JARGON)
    words = [{"start": round(w.start, 2), "word": w.word.strip()} for s in segments for w in s.words]
    wav.with_suffix(".words.json").write_text(json.dumps(words), encoding="utf-8")
    print(wav.stem, len(words), "words")
