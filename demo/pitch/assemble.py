"""The pitch GIF: Claude's terminal on the left (drawn from record.R's
events), the board on the right (its screencast, framed by the zoom
events), new targets whooshing in from the terminal and popping onto the
canvas, then an end card. Reuses take three's Timeline and cursor.

    python assemble.py <build> <demo-dir> <out.gif>
"""
import importlib.util
import math
import pathlib
import subprocess
import sys

import imageio_ffmpeg
from PIL import Image, ImageDraw, ImageFilter

build, demo, gif = sys.argv[1:4]
spec = importlib.util.spec_from_file_location("v3", pathlib.Path(demo) / "v3" / "assemble.py")
v3 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(v3)
FPS = v3.FPS

# ---- Nord ------------------------------------------------------------------------------
BG, BG1, BG2 = (46, 52, 64), (59, 66, 82), (67, 76, 94)
DIM, FG, WHITE = (118, 130, 152), (216, 222, 233), (236, 239, 244)
FROST, FROST2 = (136, 192, 208), (129, 161, 193)
GREEN, YELLOW, RED, ORANGE = (163, 190, 140), (235, 203, 139), (191, 97, 106), (208, 135, 112)

LEFT, PANE_W, H = 420, 800, 720
W = LEFT + PANE_W
PAGE = (960, 864)
MAX_ZOOM = 2.0
mono = lambda size, bold=False: v3.font("consolab.ttf" if bold else "consola.ttf", size)
sans = lambda size, bold=False: v3.font("segoeuib.ttf" if bold else "segoeui.ttf", size)
T_FONT, T_BOLD, LINE = mono(17), mono(17, True), 23
COLS = int((LEFT - 30) / T_FONT.getlength("x"))

tl = v3.Timeline(build)
K = tl.scale


def wrap(text, width):
    out, line = [], ""
    for word in text.split():
        if line and len(line) + 1 + len(word) > width:
            out.append(line)
            line = word
        else:
            line = f"{line} {word}" if line else word
    return out + [line]


# ---- The terminal ----------------------------------------------------------------------
SPIN = "|/-\\"


def term_lines(s):
    """(text, colour, bold) per line at s, and the row of the latest tool line."""
    lines, tool_row = [], None
    evs = [e for e in tl.events if e["t"] <= s and e["type"] in ("prompt", "say", "tool", "result", "answer")]
    for i, e in enumerate(evs):
        k = e["type"]
        if k == "prompt":
            f = min(1, (s - e["t"]) / 1.8)
            shown = e["text"][: int(len(e["text"]) * f)]
            for j, t in enumerate(wrap(shown, COLS - 2)):
                lines.append((("> " if j == 0 else "  ") + t, WHITE, True))
            if f < 1:  # the caret, while typing
                lines[-1] = (lines[-1][0] + ("_" if int(s * 4) % 2 else " "), WHITE, True)
            lines.append(("", FG, False))
        elif k == "say":
            for j, t in enumerate(wrap(e["text"], COLS - 2)):
                lines.append((("* " if j == 0 else "  ") + t, FG, False))
        elif k == "tool":
            done = any(x["type"] in ("tool", "result") for x in evs[i + 1:])
            mark = "*" if done else SPIN[int(s * 10) % 4]
            for j, t in enumerate(wrap(e["label"], COLS - 2)):
                lines.append(((mark + " " if j == 0 else "  ") + t, GREEN, True))
            tool_row = len(lines) - 1
        elif k == "result":
            for j, t in enumerate(wrap(e["text"], COLS - 4)):
                lines.append((("  L " if j == 0 else "    ") + t, DIM, False))
        elif k == "answer":
            lines.append(("", FG, False))
            for t in wrap(e["text"], COLS - 2):
                lines.append(("  " + t, YELLOW, True))
    return lines, tool_row


ROWS = (H - 56) // LINE


def terminal(s):
    lines, tool_row = term_lines(s)
    img = Image.new("RGB", (LEFT, H), BG)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, LEFT, 34], fill=BG1)
    for i, c in enumerate((RED, YELLOW, GREEN)):
        d.ellipse([14 + i * 20, 12, 26 + i * 20, 24], fill=c)
    d.text((84, 7), "claude  ~/churn", font=sans(16, True), fill=FG)
    top = max(0, len(lines) - ROWS)
    y = 48
    for text, colour, bold in lines[top:]:
        d.text((14, y), text, font=T_BOLD if bold else T_FONT, fill=colour)
        y += LINE
    tool_y = None if tool_row is None else 48 + (tool_row - top) * LINE + LINE // 2
    return img, tool_y


# ---- The board, framed -------------------------------------------------------------------
ASPECT = PANE_W / H


def fit(x, y, w, h):
    cx, cy = x + w / 2, y + h / 2
    w, h = max(w, PAGE[0] / MAX_ZOOM), max(h, PAGE[1] / MAX_ZOOM)
    w, h = max(w, h * ASPECT), max(h, w / ASPECT)
    if h > PAGE[1]:
        w, h = PAGE[1] * ASPECT, PAGE[1]
    if w > PAGE[0]:
        w, h = PAGE[0], PAGE[0] / ASPECT
    return (min(max(cx - w / 2, 0), PAGE[0] - w), min(max(cy - h / 2, 0), PAGE[1] - h), w, h)


HOME = fit(0, 0, *PAGE)
ZOOMS = tl.of("zoom")


def crop_at(s):
    r = HOME
    for e in ZOOMS:
        if e["t"] > s:
            break
        goal = fit(e["x"], e["y"], e["w"], e["h"])
        f = v3.ease(min(1, (s - e["t"]) / 0.6))
        r = tuple(a + (b - a) * f for a, b in zip(r, goal))
    return r


def to_pane(r, x, y):
    """A page point, in pane pixels under crop r."""
    return (x - r[0]) * PANE_W / r[2], (y - r[1]) * H / r[3]


_frames = {}


def board(s):
    n = tl.frame_at(s)
    if n not in _frames:
        _frames.clear()
        _frames[n] = Image.open(f"{build}/frames/{n:06d}.jpg").convert("RGBA")
    img = _frames[n].copy()
    v3.draw_ripples(img, tl, s)
    cx, cy = tl.cursor_at(s)
    v3.draw_cursor(img, cx * K, cy * K, K)
    r = crop_at(s)
    x, y, w, h = (v * K for v in r)
    return img.resize((PANE_W, H), Image.LANCZOS, box=(x, y, x + w, y + h)), r


# ---- Pops: each new target whooshes in from the terminal and pops onto the canvas ---------
FLY, POP, STAGGER = 0.28, 0.45, 0.09
pops = []
for e in tl.of("pop"):
    batch = [p for p in pops if abs(p["t"] - e["t"]) < 0.5]
    pops.append(dict(e, arrive=e["t"] + FLY + STAGGER * len(batch)))


def draw_pops(frame, pane, r, s, tool_y):
    d = ImageDraw.Draw(frame, "RGBA")
    for p in pops:
        if not (p["t"] <= s < p["arrive"] + POP):
            continue
        x0, y0 = to_pane(r, p["x"], p["y"])
        x1, y1 = to_pane(r, p["x"] + p["w"], p["y"] + p["h"])
        box = tuple(int(v) for v in (x0 - 3, y0 - 3, x1 + 3, y1 + 3))
        cx, cy = LEFT + (x0 + x1) / 2, (y0 + y1) / 2
        if s < p["arrive"]:
            # Not landed yet: the canvas where it will be, and the streak flying in.
            under = pane.getpixel((max(0, box[0] - 4), max(0, min(H - 1, box[1] - 4))))
            ImageDraw.Draw(pane).rectangle(box, fill=under)
            f = v3.ease(max(0, (s - (p["arrive"] - FLY)) / FLY))
            if s < p["arrive"] - FLY:
                continue
            sx, sy = LEFT - 6, tool_y or H / 2
            hx, hy = sx + (cx - sx) * f, sy + (cy - sy) * f - math.sin(math.pi * f) * 40
            for i in range(14):  # the tail, fading
                g = max(0, f - i * 0.025)
                tx, ty = sx + (cx - sx) * g, sy + (cy - sy) * g - math.sin(math.pi * g) * 40
                a = int(200 * (1 - i / 14))
                rad = 5 * (1 - i / 16)
                d.ellipse([tx - rad, ty - rad, tx + rad, ty + rad], fill=FROST + (a,))
            d.ellipse([hx - 7, hy - 7, hx + 7, hy + 7], fill=WHITE + (240,))
        else:
            g = (s - p["arrive"]) / POP
            # The node, scaled up from small with an overshoot.
            z = 0.55 + 0.45 * v3.back_out(min(1, g / 0.7))
            if z < 0.999:
                crop = pane.crop(box)
                under = pane.getpixel((max(0, box[0] - 4), max(0, min(H - 1, box[1] - 4))))
                ImageDraw.Draw(pane).rectangle(box, fill=under)
                sw, sh = max(1, int(crop.width * z)), max(1, int(crop.height * z))
                pane.paste(crop.resize((sw, sh), Image.LANCZOS),
                           (int((box[0] + box[2]) / 2 - sw / 2), int((box[1] + box[3]) / 2 - sh / 2)))
            # A ring, out and fading.
            rr = 10 + 46 * v3.ease(g)
            a = int(230 * (1 - g))
            hw, hh = (x1 - x0) / 2 + rr * 0.5, (y1 - y0) / 2 + rr * 0.5
            d.rounded_rectangle([cx - hw, cy - hh, cx + hw, cy + hh], 12, outline=FROST + (a,), width=3)
            for k in range(6):  # sparks
                ang = k * math.pi / 3 + 0.4
                r0, r1 = 18 + 50 * g, 28 + 60 * g
                d.line([cx + math.cos(ang) * (hw + r0 - 18), cy + math.sin(ang) * (hh + r0 - 18),
                        cx + math.cos(ang) * (hw + r1 - 18), cy + math.sin(ang) * (hh + r1 - 18)],
                       fill=YELLOW + (a,), width=3)


def render(s):
    term, tool_y = terminal(s)
    pane, r = board(s)
    frame = Image.new("RGB", (W, H), BG)
    frame.paste(term, (0, 0))
    overlay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw_pops(overlay, pane, r, s, tool_y)
    frame.paste(pane.convert("RGB"), (LEFT, 0))
    ImageDraw.Draw(frame).line([LEFT, 0, LEFT, H], fill=BG2, width=2)
    frame = Image.alpha_composite(frame.convert("RGBA"), overlay)
    return frame.convert("RGB")


# ---- The end card --------------------------------------------------------------------------
def mark(d, x, y, k, colour):
    """The Pulse mark (dev/logo/mark-white.svg), at x, y, k pixels per unit."""
    pts = [(3, 32), (14, 32), (20, 18), (29, 46), (35, 32), (40, 32)]
    d.line([(x + px * k, y + py * k) for px, py in pts], fill=colour, width=int(4 * k), joint="curve")
    for px, py in (pts[0], pts[-1]):
        d.ellipse([x + px * k - 2 * k, y + py * k - 2 * k, x + px * k + 2 * k, y + py * k + 2 * k], fill=colour)
    d.ellipse([x + 40 * k, y + 22 * k, x + 60 * k, y + 42 * k], outline=colour, width=int(4 * k))
    d.ellipse([x + 46.5 * k, y + 28.5 * k, x + 53.5 * k, y + 35.5 * k], fill=colour)


def end_card():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    k = 2.2
    title = sans(64, True)
    tw = 64 * k + 24 + title.getlength("targetsboard")
    x = (W - tw) / 2
    mark(d, x, 250 - 32 * k + 10, k, FROST)
    d.text((x + 64 * k + 24, 212), "targetsboard", font=title, fill=WHITE)
    for text, y, f, c in (("Your {targets} pipeline, live. Built with Claude, run on the board.", 330, sans(28), FG),
                          ('install.packages("targetsboard")', 410, mono(28), YELLOW)):
        d.text(((W - f.getlength(text)) / 2, y), text, font=f, fill=c)
    return img


# ---- Encode ---------------------------------------------------------------------------------
def main():
    ff = imageio_ffmpeg.get_ffmpeg_exe()
    take = pathlib.Path(build) / "take.mp4"
    proc = subprocess.Popen([ff, "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                             "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-crf", "10", "-pix_fmt", "yuv444p", str(take)],
                            stdin=subprocess.PIPE)
    samples = tl.samples()
    last, cuts = None, {}
    stills = [int(a) for a in sys.argv[4:]]
    for i, s in enumerate(samples):
        f = render(s)
        for c, src in tl.cuts.items():
            if 0 <= i - c < v3.DISSOLVE * FPS:
                if c not in cuts:
                    cuts[c] = render(src)
                f = Image.blend(cuts[c], f, v3.ease((i - c + 1) / (v3.DISSOLVE * FPS)))
        if i in stills:
            f.save(f"{build}/still_{i:04d}.png")
        proc.stdin.write(f.tobytes())
        last = f
    card = end_card()
    for i in range(int(0.5 * FPS)):
        proc.stdin.write(Image.blend(last, card, (i + 1) / (0.5 * FPS)).tobytes())
    for i in range(int(2.5 * FPS)):
        proc.stdin.write(card.tobytes())
    proc.stdin.close()
    proc.wait()
    print(f"{len(samples) / FPS:.1f} s of take + 3 s card")
    vf = (f"fps=10,scale=960:-1:flags=lanczos,mpdecimate=hi=512:lo=256:frac=0.5,split[a][b];"
          "[a]palettegen=stats_mode=diff:max_colors=128[p];[b][p]paletteuse=dither=none:diff_mode=rectangle")
    subprocess.run([ff, "-y", "-loglevel", "error", "-i", str(take), "-vf", vf, "-loop", "0", "-final_delay", "200", gif],
                   check=True)
    print(f"{gif}: {pathlib.Path(gif).stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
