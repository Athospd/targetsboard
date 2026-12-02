"""Builds the README's GIF (#438), also the site's home page: an error
found, fixed and rebuilt, nothing else rerunning, in Nord dark.

  1. record.R            drives the board and logs every event   -> build/
  2. ../v4/assemble.py   renders it: cuts, cursor, camera, the fix's code card
  3. ffmpeg              build/take.mp4, then a shared palette, still
                         frames merged                           -> build/readme-demo.gif

    python demo/readme/make-readme-gif.py              # everything
    python demo/readme/make-readme-gif.py --no-record  # reuse the recording
    python demo/readme/make-readme-gif.py --no-record --gif-only  # reuse the render too

Needs what ../v4/make-demo-v4.py needs; R CMD INSTALL . first, from main.
The GIF goes to the media branch at demo/readme-demo.gif, in place (#158):
neither it nor build/ is committed here.
"""
import importlib.util
import os
import pathlib
import subprocess
import sys

import imageio_ffmpeg

HERE = pathlib.Path(__file__).resolve().parent
DEMO = HERE.parent
ROOT = DEMO.parent
OUT = HERE / "build"
GIF = OUT / "readme-demo.gif"
WIDTH, FPS = 960, 10   # the README's width; 10 fps keeps it under ~2.5 MB (#438)

sys.path.insert(0, str(DEMO))
from common import rscript  # noqa: E402


def run(*args):
    env = dict(os.environ, DEMO_DIR=str(DEMO), DEMO_OUT=str(OUT), NOT_CRAN="true")
    subprocess.run(list(args), cwd=ROOT, env=env, check=True)


def frames():
    """Take four's render of the whole take, its cuts and speed ramps, with
    no captions or chapter cards: a GIF can't carry them at this size."""
    spec = importlib.util.spec_from_file_location("v4", DEMO / "v4" / "assemble.py")
    v4 = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(v4)
    tl = v4.timeline(str(OUT))
    cache = {}
    for s in tl.samples():
        yield v4.render(tl, str(OUT), s, cache, chapters=False, captions=False), v4.FPS, (v4.W, v4.H)


def main():
    OUT.mkdir(exist_ok=True)
    if "--no-record" not in sys.argv:
        run(rscript(), str(HERE / "record.R"))
    ff = imageio_ffmpeg.get_ffmpeg_exe()
    take = OUT / "take.mp4"
    if "--gif-only" not in sys.argv:  # render once; the GIF's settings are tuned from it
        it = frames()
        first, fps, (w, h) = next(it)
        proc = subprocess.Popen(
            [ff, "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w}x{h}",
             "-r", str(fps), "-i", "-", "-c:v", "libx264", "-crf", "10", "-pix_fmt", "yuv444p", str(take)],
            stdin=subprocess.PIPE)
        proc.stdin.write(first.convert("RGB").tobytes())
        for f, _, _ in it:
            proc.stdin.write(f.convert("RGB").tobytes())
        proc.stdin.close()
        proc.wait()
    # mpdecimate drops the frames that barely change; palettegen's stats_mode=diff
    # spends the 256 colours on what moves; no dither, as flat UI colours compress.
    vf = (f"fps={FPS},scale={WIDTH}:-1:flags=lanczos,mpdecimate=hi=512:lo=256:frac=0.5,split[a][b];"
          "[a]palettegen=stats_mode=diff:max_colors=128[p];[b][p]paletteuse=dither=none:diff_mode=rectangle")
    subprocess.run([ff, "-y", "-loglevel", "error", "-i", str(take), "-vf", vf, "-loop", "0", str(GIF)], check=True)
    print(f"{GIF}: {GIF.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
