"""A lens in the middle that magnifies the prompt while it is typed, then
fades out when it is submitted. Run after assemble.py:

    python lens.py <in.gif> <out.gif> <ffmpeg>     # the GIF, 10 fps
    python lens.py <take.mp4> <out.mp4> <ffmpeg>   # the MP4, as README says

Only the first seconds change; the rest is re-encoded with the same settings
(the GIF's palette as in assemble.py, the MP4's as in README). The length
is unchanged.
"""
import re
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageSequence

src, dst, ff = sys.argv[1:4]
VIDEO = src.lower().endswith(".mp4")

FROST, BG = (136, 192, 208), (46, 52, 64)  # Nord frost, Nord0
Z, PAD, FADE = 2.4, 18, 0.3                 # zoom, lens padding (GIF px), fade (s)


def ease(t):
    return 1 - (1 - t) ** 3


def geometry(W, H):
    k = W / 960  # the GIF is 960 px wide; the MP4 is the same picture, larger
    src_box = tuple(round(v * k) for v in (8, 34, 312, 90))  # the prompt's three lines
    zw, zh = round((src_box[2] - src_box[0]) * Z), round((src_box[3] - src_box[1]) * Z)
    pad = round(PAD * k)
    lens_box = (W // 2 - zw // 2 - pad, H // 2 - zh // 2 - pad, W // 2 + zw // 2 + pad, H // 2 + zh // 2 + pad)
    rows = {"prompt": tuple(round(v * k) for v in (0, 36, 330, 56)),   # the prompt's first line
            "reply": tuple(round(v * k) for v in (0, 104, 330, 128))}  # Claude's first answer
    return k, src_box, (zw, zh), pad, lens_box, rows


def lit(img, box):
    """Whether a row has text: bright pixels on the dark terminal."""
    return max(img.crop(box).convert("L").getextrema()) > 150


def lens(base, a, geo):
    k, sb, (zw, zh), pad, lb, _ = geo
    if a <= 0:
        return base
    layer = Image.blend(base, Image.new("RGB", base.size, (0, 0, 0)), 0.45)
    shadow = Image.new("L", base.size, 0)
    ImageDraw.Draw(shadow).rounded_rectangle((lb[0] + 4 * k, lb[1] + 8 * k, lb[2] + 4 * k, lb[3] + 8 * k), 14 * k, fill=160)
    layer = Image.composite(Image.new("RGB", base.size, (0, 0, 0)), layer, shadow.filter(ImageFilter.GaussianBlur(10 * k)))
    card = Image.new("RGB", (lb[2] - lb[0], lb[3] - lb[1]), BG)
    card.paste(base.crop(sb).resize((zw, zh), Image.LANCZOS), (pad, pad))
    mask = Image.new("L", card.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, card.width - 1, card.height - 1), 12 * k, fill=255)
    layer.paste(card, lb[:2], mask)
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle(lb, 12 * k, outline=FROST, width=max(2, round(2 * k)))
    # The real prompt stays bright and outlined under the dim: the eye links the two.
    layer.paste(base.crop(sb), sb[:2])
    d.rounded_rectangle((sb[0] - 4 * k, sb[1] - 4 * k, sb[2] + 4 * k, sb[3] + 4 * k), 6 * k, outline=FROST, width=1)
    return Image.blend(base, layer, a)


def alpha(i, fps, typing, submit):
    """The lens's opacity at frame i: in over FADE before typing starts, out over FADE after submission."""
    n = round(FADE * fps)
    if typing - n <= i < typing:
        return ease((i - typing + n + 1) / n)
    if typing <= i < submit:
        return 1.0
    if submit <= i < submit + n:
        return 1 - ease((i - submit + 1) / (n + 1))
    return 0.0


def cues(frames, rows):
    typing = next(i for i, f in enumerate(frames) if lit(f, rows["prompt"]))
    submit = next(i for i, f in enumerate(frames) if i > typing and lit(f, rows["reply"]))
    return typing, submit


if not VIDEO:
    im = Image.open(src)
    frames = []  # one RGB image per 100 ms
    for f in ImageSequence.Iterator(im):
        frames += [f.convert("RGB")] * max(1, round(f.info["duration"] / 100))
    W, H = frames[0].size
    geo = geometry(W, H)
    typing, submit = cues(frames, geo[5])
    print(f"{len(frames) / 10:.1f} s; typing at {typing / 10:.1f} s, submitted at {submit / 10:.1f} s")
    frames = [lens(f, alpha(i, 10, typing, submit), geo) for i, f in enumerate(frames)]
    vf = ("mpdecimate=hi=512:lo=256:frac=0.5,split[a][b];"
          "[a]palettegen=stats_mode=diff:max_colors=128[p];[b][p]paletteuse=dither=none:diff_mode=rectangle")
    p = subprocess.Popen([ff, "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                          "-r", "10", "-i", "-", "-vf", vf, "-loop", "0", "-final_delay", "200", dst], stdin=subprocess.PIPE)
    for f in frames:
        p.stdin.write(f.tobytes())
    p.stdin.close()
    p.wait()
else:
    probe = subprocess.run([ff, "-i", src], capture_output=True, text=True).stderr
    W, H = map(int, re.search(r", (\d{3,5})x(\d{3,5})", probe).groups())
    fps = float(re.search(r"([\d.]+) fps", probe).group(1))
    geo = geometry(W, H)
    size = W * H * 3

    def read():
        p = subprocess.Popen([ff, "-loglevel", "error", "-i", src, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                             stdout=subprocess.PIPE)
        while (b := p.stdout.read(size)) and len(b) == size:
            yield Image.frombytes("RGB", (W, H), b)
        p.wait()

    # First pass: when the typing starts and when the prompt is submitted
    # (only the first seconds are read).
    head = []
    for f in read():
        head.append(f.crop((0, 0, round(330 * geo[0]), round(140 * geo[0]))))
        if len(head) > 2 * fps and lit(f, geo[5]["reply"]):
            break
    typing = next(i for i, f in enumerate(head) if lit(f, geo[5]["prompt"]))
    submit = next(i for i, f in enumerate(head) if i > typing and lit(f, geo[5]["reply"]))
    print(f"{W}x{H} at {fps:g} fps; typing at {typing / fps:.1f} s, submitted at {submit / fps:.1f} s")
    out = subprocess.Popen([ff, "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                            "-r", f"{fps:g}", "-i", "-", "-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=44100",
                            "-shortest", "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
                            "-c:a", "aac", dst], stdin=subprocess.PIPE)
    for i, f in enumerate(read()):
        out.stdin.write(lens(f, alpha(i, fps, typing, submit), geo).tobytes())
    out.stdin.close()
    out.wait()
