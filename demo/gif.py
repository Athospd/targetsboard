"""Builds a GIF take (#438's README GIF, #434's articles) in Nord dark.
A take is a folder with a record.R; its GIF is named after the folder.

  1. <take>/record.R     drives the board through gif-take.R, logs events -> <take>/build/
  2. v4/assemble.py      renders it: cuts, cursor, camera, code cards
  3. ffmpeg              build/take.mp4, then a shared palette, still
                         frames merged                     -> <take>/build/<take>.gif

    python demo/gif.py readme                          # everything
    python demo/gif.py articles/get-started --no-record           # reuse the recording
    python demo/gif.py articles/get-started --no-record --gif-only  # reuse the render too

Needs what v4/make-demo-v4.py needs; R CMD INSTALL . first, from main.
GIFs go to the media branch (#158): neither they nor build/ are committed here.
"""
import importlib.util
import os
import pathlib
import subprocess
import sys

import imageio_ffmpeg

DEMO = pathlib.Path(__file__).resolve().parent
ROOT = DEMO.parent
args = [a for a in sys.argv[1:] if not a.startswith("--")]
if len(args) != 1:
    raise SystemExit("usage: python demo/gif.py <take folder, e.g. readme> [--no-record] [--gif-only]")
HERE = DEMO / args[0]
OUT = HERE / "build"
GIF = OUT / f"{HERE.name}.gif"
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
    # mpdecimate drops the frames that barely change (so the closing hold has
    # no frames left: final_delay holds the last one 2 s); palettegen's stats_mode=diff
    # spends the 256 colours on what moves; no dither, as flat UI colours compress.
    vf = (f"fps={FPS},scale={WIDTH}:-1:flags=lanczos,mpdecimate=hi=512:lo=256:frac=0.5,split[a][b];"
          "[a]palettegen=stats_mode=diff:max_colors=128[p];[b][p]paletteuse=dither=none:diff_mode=rectangle")
    subprocess.run([ff, "-y", "-loglevel", "error", "-i", str(take), "-vf", vf, "-loop", "0", "-final_delay", "200", str(GIF)], check=True)
    print(f"{GIF}: {GIF.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
