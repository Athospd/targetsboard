"""Builds take five: "Your first targets pipeline", a ~3-minute tutorial
for first-timers. A real Claude Code session (session.json), replayed next
to the board, in Nord dark.

  1. record.R     replays the session against a fresh project and records the board -> build/
  2. assemble.py  with "-": the clips trimmed and levelled, and the beat plan        -> build/voice/
  3. words.py     each clip's word timings (faster-whisper), for the anchors        -> build/voice/*.words.json
  4. assemble.py  the terminal, the editor, the board framed, captions, cards, and
                  the narration, each beat fitted to its clip                        -> the video

    python demo/v5/make-demo-v5.py <voice-folder>              # everything
    python demo/v5/make-demo-v5.py <voice-folder> --no-record  # reuse the recording

<voice-folder> holds the narration, one clip per beat: 01 to 09 (.wav, .m4a,
.mp3), read from the script in narration.md.

Needs what ../v4/make-demo-v4.py needs, plus nycflights13 and Quarto; R CMD
INSTALL . first, from main. The project is made in C:/Users/Public/flights
(DEMO_PROJECT), since the board shows its path. To capture a new session,
see session.py. The video and build/ are not committed (#158).
"""
import os
import pathlib
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
DEMO = HERE.parent
ROOT = DEMO.parent
OUT = HERE / "build"
VIDEO = HERE / "targetsboard-demo-v5.mp4"

sys.path.insert(0, str(DEMO))
from common import rscript  # noqa: E402


def run(*args):
    env = dict(os.environ, DEMO_DIR=str(DEMO), DEMO_OUT=str(OUT), NOT_CRAN="true")
    env.setdefault("DEMO_PROJECT", "C:/Users/Public/flights")
    subprocess.run(list(args), cwd=ROOT, env=env, check=True)


def main():
    OUT.mkdir(exist_ok=True)
    if "--no-record" not in sys.argv:
        run(rscript(), str(HERE / "record.R"))
    run(sys.executable, str(HERE / "assemble.py"), str(OUT), sys.argv[1], "-")
    run(sys.executable, str(HERE / "words.py"), str(OUT))
    run(sys.executable, str(HERE / "assemble.py"), str(OUT), sys.argv[1], str(VIDEO))
    print(VIDEO)


if __name__ == "__main__":
    main()
