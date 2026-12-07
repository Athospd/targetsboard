"""Add a magnifying lens on the typed prompt at the start of pitch.gif.

    python lens.py <in.gif> <out.gif> <ffmpeg>

Frames after the prompt's submission are untouched (re-encoded with the
same palette settings as assemble.py). Total duration is unchanged.
"""
import subprocess, sys
from PIL import Image, ImageSequence, ImageDraw, ImageFilter

src, dst, ff = sys.argv[1:4]
im = Image.open(src)
W, H = im.size
frames = []  # one RGB image per 100 ms
for f in ImageSequence.Iterator(im):
    rgb = f.convert("RGB")
    frames += [rgb] * max(1, round(f.info["duration"] / 100))

SRC = (8, 34, 312, 90)           # the prompt's three lines
Z = 2.4
PAD = 18
FROST, BG = (136, 192, 208), (46, 52, 64)   # Nord frost, Nord0
zw, zh = int((SRC[2] - SRC[0]) * Z), int((SRC[3] - SRC[1]) * Z)
LENS = (W // 2 - zw // 2 - PAD, H // 2 - zh // 2 - PAD, W // 2 + zw // 2 + PAD, H // 2 + zh // 2 + PAD)

def ease(t): return 1 - (1 - t) ** 3

def lens(base, a, prog=1.0):
    """a: opacity 0..1; prog: 1 = in the middle, 0 = shrunk onto the prompt."""
    out = base.copy()
    if a <= 0: return out
    dim = Image.blend(out, Image.new("RGB", out.size, (0, 0, 0)), 0.45 * a)
    # the box, interpolated between the prompt's place and the middle
    bx = [s + (l - s) * prog for s, l in zip((SRC[0] - PAD / Z, SRC[1] - PAD / Z, SRC[2] + PAD / Z, SRC[3] + PAD / Z), LENS)]
    bx = [int(round(v)) for v in bx]
    w, h = bx[2] - bx[0], bx[3] - bx[1]
    zoom = base.crop(SRC).resize((zw, zh), Image.LANCZOS)
    card = Image.new("RGB", (zw + 2 * PAD, zh + 2 * PAD), BG)
    card.paste(zoom, (PAD, PAD))
    card = card.resize((w, h), Image.LANCZOS)
    layer = dim.copy()
    # shadow
    sh = Image.new("L", out.size, 0)
    ImageDraw.Draw(sh).rounded_rectangle((bx[0] + 4, bx[1] + 8, bx[2] + 4, bx[3] + 8), 14, fill=160)
    sh = sh.filter(ImageFilter.GaussianBlur(10))
    layer = Image.composite(Image.new("RGB", out.size, (0, 0, 0)), layer, sh)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), 12, fill=255)
    layer.paste(card, (bx[0], bx[1]), mask)
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle(bx, 12, outline=FROST, width=2)
    # keep the real prompt bright and outlined under the dim, so the eye links the two
    layer.paste(base.crop(SRC), SRC[:2])
    d.rounded_rectangle((SRC[0] - 4, SRC[1] - 4, SRC[2] + 4, SRC[3] + 4), 6, outline=FROST, width=1)
    return Image.blend(out, layer, a)

# Timeline (100 ms slots): 0-6 empty prompt; typing from 7; the full prompt
# holds until slot 32; slot 33 shows Claude's first answer (submitted).
SUBMIT = next(i for i in range(len(frames)) if i > 20 and frames[i].crop((0, 100, 330, 130)).getextrema()[0][1] > 120)
print("slots", len(frames), "submitted at slot", SUBMIT)
IN = (4, 7)            # fade in over the empty prompt's last 300 ms
OUT = 3                # fade out in the first 300 ms after submit
for i in range(IN[0], SUBMIT + OUT):
    if i < IN[1]:
        t = ease((i - IN[0] + 1) / (IN[1] - IN[0])); frames[i] = lens(frames[i], t)
    elif i < SUBMIT:
        frames[i] = lens(frames[i], 1.0)
    else:
        t = (i - SUBMIT + 1) / (OUT + 1)
        frames[i] = lens(frames[i], 1 - ease(t))

vf = ("mpdecimate=hi=512:lo=256:frac=0.5,split[a][b];"
      "[a]palettegen=stats_mode=diff:max_colors=128[p];[b][p]paletteuse=dither=none:diff_mode=rectangle")
p = subprocess.Popen([ff, "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                      "-r", "10", "-i", "-", "-vf", vf, "-loop", "0", "-final_delay", "200", dst], stdin=subprocess.PIPE)
for f in frames: p.stdin.write(f.tobytes())
p.stdin.close(); p.wait()
