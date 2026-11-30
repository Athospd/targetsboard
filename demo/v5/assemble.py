"""Assembles take five: a first-timer's first targets pipeline, with Claude
in a terminal beside the board, narrated. From what record.R left in <out>:
the board's screencast on the right, framed on what each moment is about;
on the left, Claude's terminal and the editor, drawn from the events it
logged (the prompts, Claude's messages and tool calls, its answers, and
every file written); captions along the bottom. Each beat record.R marked
takes the length of its narration clip (01 to 09, in <voice>): the footage
is sped up or slowed to fit. Uses take three's Timeline (cuts, cursor).

    python demo/v5/assemble.py <out> <voice-folder> <video|-> [--stills 10 40]

With "-" for the video it prints each beat's length and the total.
"""
import difflib
import importlib.util
import json
import pathlib
import re
import subprocess
import sys
import wave

import imageio_ffmpeg
from PIL import Image, ImageDraw

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("v3", HERE.parent / "v3" / "assemble.py")
v3 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(v3)
FPS, W, H = v3.FPS, 1920, 1080
FF = imageio_ffmpeg.get_ffmpeg_exe()

# ---- Nord ---------------------------------------------------------------------------
BG = (46, 52, 64)        # nord0
BG1 = (59, 66, 82)       # nord1
BG2 = (67, 76, 94)       # nord2
EDIT_BG = (39, 44, 54)
DIM = (118, 130, 152)
FG = (216, 222, 233)     # nord4
WHITE = (236, 239, 244)  # nord6
FROST = (136, 192, 208)  # nord8
GREEN = (163, 190, 140)  # nord14
YELLOW = (235, 203, 139) # nord13
RED = (191, 97, 106)     # nord11
BAND = (36, 41, 51)

LEFT = 820                 # the left column: terminal over editor
TERM_H = 560
BOARD = (LEFT, 0, W, 960)  # the board's pane
PAGE = (1180, 960)         # the board's page, in CSS pixels
MAX_ZOOM = 2.0             # the screencast is at twice CSS pixels: sharp up to 2x
TITLE = 4.0
END_PAD = 1.5
FASTEST = 2.2              # a beat's footage plays at most this fast
FINAL_HOLD = 2.5           # seconds on the last frame, before the end card

mono = lambda size, bold=False: v3.font("consolab.ttf" if bold else "consola.ttf", size)
sans = lambda size, bold=False: v3.font("segoeuib.ttf" if bold else "segoeui.ttf", size)
T_FONT, T_BOLD, LINE = mono(19), mono(19, True), 26
E_FONT, E_LINE = mono(17), 24


def plain(text):
    """Claude's markdown, as a terminal shows it."""
    text = re.sub(r"\*\*(.+?)\*\*", r"\1", text)
    text = re.sub(r"^#+\s*", "", text, flags=re.M)
    return text.replace("`", "")


def wrap(text, width, offset=0):
    """Greedy word wrap that keeps each line's start offset in text."""
    out, pos = [], 0
    for para in text.split("\n"):
        start = pos
        line_start, line_end = None, None
        for m in re.finditer(r"\S+", para):
            if line_start is None:
                line_start, line_end = m.start(), m.end()
            elif m.end() - line_start <= width:
                line_end = m.end()
            else:
                out.append((para[line_start:line_end], offset + start + line_start, offset + start + line_end))
                line_start, line_end = m.start(), m.end()
        if line_start is None:
            out.append(("", offset + start, offset + start))
        else:
            out.append((para[line_start:line_end], offset + start + line_start, offset + start + line_end))
        pos += len(para) + 1
    return out


# ---- The terminal -----------------------------------------------------------------------
COLS = int((LEFT - 36) / T_FONT.getlength("x"))
ROWS = (TERM_H - 44) // LINE


def term_lines(tl, s):
    """Every line the terminal holds at s: (text, colour, bold, highlight),
    and the line the view should end at."""
    lines, end, say_at = [], None, {}
    events = [e for e in tl.events if e["t"] <= s and e["type"] in ("prompt", "say", "tool", "result", "answer")]
    for e in events:
        k = e["type"]
        if k == "prompt":
            if lines:
                lines.append(("", FG, False, False))
            dur = max(0.4, min(3, 0.4 + len(e["text"]) * 0.018) - 0.4)
            shown = e["text"][: int(len(e["text"]) * min(1, (s - e["t"]) / dur))]
            for i, (t, _, _) in enumerate(wrap(shown, COLS - 2)):
                lines.append((("> " if i == 0 else "  ") + t, WHITE, True, False))
            lines.append(("", FG, False, False))
            end = None
        elif k == "say":
            say_at[e["text"].strip()] = len(lines)
            for i, (t, _, _) in enumerate(wrap(plain(e["text"]), COLS - 2)):
                lines.append((("* " if i == 0 else "  ") + t, FG, False, False))
        elif k == "tool":
            lines.append(("* " + e["label"][: COLS - 2], GREEN, True, False))
        elif k == "result":
            body = [x for x in e["text"].replace("\r", "").split("\n") if x.strip()]
            if body:
                more = f"  (+{len(body) - 1} lines)" if len(body) > 1 else ""
                lines.append(("  L " + (body[0].strip() + more)[: COLS - 4], DIM, False, False))
        elif k == "answer":
            if e["text"].strip() in say_at:  # the answer repeats Claude's last message: show it once
                del lines[say_at[e["text"].strip()]:]
            text = plain(e["text"])
            spans = []
            for q in e.get("quotes", []):
                i = text.find(plain(q))
                if i >= 0:
                    spans.append((i, i + len(plain(q))))
            a0 = len(lines)
            lines.append(("", FG, False, False))
            last_q = None
            for t, a, b in wrap(text, COLS - 2):
                hit = any(a < qb and b > qa for qa, qb in spans)
                if hit:
                    last_q = len(lines)
                lines.append(("  " + t, YELLOW if hit else FG, hit, hit))
            # Show the answer from its top, then scroll down to its quotes.
            first = min(len(lines), a0 + ROWS)
            target = max(first, min(len(lines), (last_q or 0) + 4))
            f = v3.ease(min(1, max(0, (s - e["t"] - 1.2) / 2.2)))
            end = round(first + (target - first) * f)
    return lines, end if end is not None else len(lines)


def terminal(tl, s, cache):
    lines, end = term_lines(tl, s)
    key = (len(lines), end, lines[-1] if lines else None)
    if cache.get("term_key") == key:
        return cache["term"]
    img = Image.new("RGBA", (LEFT, TERM_H), BG + (255,))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, LEFT, 34], fill=BG1)
    for i, c in enumerate((RED, YELLOW, GREEN)):
        d.ellipse([14 + i * 20, 12, 26 + i * 20, 24], fill=c)
    d.text((84, 7), "claude  ~/flights", font=sans(16, True), fill=FG)
    y = 44
    for text, colour, bold, hl in lines[max(0, end - ROWS): end]:
        if hl:
            d.rectangle([10, y - 2, LEFT - 10, y + LINE - 3], fill=(76, 70, 60))
        d.text((18, y), text, font=T_BOLD if bold else T_FONT, fill=colour)
        y += LINE
    cache["term_key"], cache["term"] = key, img
    return img


# ---- The editor ---------------------------------------------------------------------------
EDIT_H = 960 - TERM_H
E_ROWS = (EDIT_H - 44) // E_LINE
E_COLS = int((LEFT - 60) / E_FONT.getlength("x"))


def editor_state(tl, s):
    """The file on show at s: its path, lines, the changed lines, and who wrote it."""
    e = tl.latest("file", s)
    if e is None:
        return None
    before, after = e["before"].split("\n"), e["content"].split("\n")
    age = s - e["t"]
    changed = set()
    ops = [op for op in difflib.SequenceMatcher(a=before, b=after).get_opcodes() if op[0] != "equal"]
    for _, _, _, j1, j2 in ops:
        changed.update(range(j1, j2))
    shown, col = after, 0
    if not e["before"]:
        # A new file fills in, line by line.
        shown = after[: int(len(after) * min(1, age / 2.2)) + 1]
    elif e["user"] and len(ops) == 1 and ops[0][0] == "replace" and ops[0][2] - ops[0][1] == 1:
        # The author types the change in.
        i1, j1 = ops[0][1], ops[0][3]
        old, new = before[i1], after[j1]
        p = 0
        while p < min(len(old), len(new)) and old[p] == new[p]:
            p += 1
        q = 0
        while q < min(len(old), len(new)) - p and old[-1 - q] == new[-1 - q]:
            q += 1
        inserted = new[p: len(new) - q]
        k = int(len(inserted) * min(1, max(0, age - 0.3) / 2.4))
        shown = after[:j1] + [new[:p] + inserted[:k] + new[len(new) - q:]] + after[j1 + 1:]
        col = max(0, p + k - E_COLS + 8)  # scroll right to follow the typing
    focus = min(changed) if changed else 0
    if not e["before"]:
        focus = len(shown) - 1
    return e["path"], shown, changed, e["user"], age, focus, col


def editor(tl, s, cache):
    st = editor_state(tl, s)
    key = None if st is None else (st[0], tuple(st[1]), round(min(st[4], 6), 1), st[6])
    if cache.get("edit_key") == key and "edit" in cache:
        return cache["edit"]
    img = Image.new("RGBA", (LEFT, EDIT_H), EDIT_BG + (255,))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, LEFT, 34], fill=BG1)
    d.line([0, 0, LEFT, 0], fill=BG2, width=2)
    if st is None:
        d.text((16, 7), "No file open", font=sans(16), fill=DIM)
    else:
        path, shown, changed, user, age, focus, col = st
        who = "edited by you" if user else "written by Claude"
        d.rectangle([0, 0, 18 + sans(16, True).getlength(path + "   ") + sans(14).getlength(who) + 18, 34], fill=EDIT_BG)
        d.text((18, 7), path, font=sans(16, True), fill=WHITE)
        d.text((18 + sans(16, True).getlength(path + "   "), 9), who, font=sans(14), fill=YELLOW if user else FROST)
        top = max(0, min(focus - E_ROWS // 2, len(shown) - E_ROWS))
        tint = max(0.0, 1 - max(0, age - 2.5) / 3)
        y = 44
        for i in range(top, min(len(shown), top + E_ROWS)):
            if i in changed and tint > 0:
                c, a = (YELLOW if user else GREEN), 48 * tint
                d.rectangle([0, y - 2, LEFT, y + E_LINE - 3], fill=tuple(int(EDIT_BG[x] + (c[x] - EDIT_BG[x]) * a / 255) for x in range(3)))
            d.text((10, y), f"{i + 1:>3}", font=E_FONT, fill=DIM)
            line = shown[i]
            d.text((56, y), line[col:][:E_COLS], font=E_FONT,
                   fill=DIM if line.lstrip().startswith("#") else FG)
            y += E_LINE
    cache["edit_key"], cache["edit"] = key, img
    return img


# ---- The board, framed ---------------------------------------------------------------------------
PANE_W, PANE_H = BOARD[2] - BOARD[0], BOARD[3] - BOARD[1]
ASPECT = PANE_W / PANE_H


def fit(x, y, w, h):
    """The crop of the page, at the pane's aspect, that shows x, y, w, h."""
    cx, cy = x + w / 2, y + h / 2
    w, h = max(w, PANE_W / MAX_ZOOM), max(h, PANE_H / MAX_ZOOM)
    w, h = max(w, h * ASPECT), max(h, w / ASPECT)
    if h > PAGE[1]:
        w, h = PAGE[1] * ASPECT, PAGE[1]
    if w > PAGE[0]:
        w, h = PAGE[0], PAGE[0] / ASPECT
    return (min(max(cx - w / 2, 0), PAGE[0] - w), min(max(cy - h / 2, 0), PAGE[1] - h), w, h)


HOME = fit(0, 0, *PAGE)


def crop_at(tl, s):
    r = HOME
    for e in tl.of("zoom"):
        if e["t"] > s:
            break
        goal = fit(e["x"], e["y"], e["w"], e["h"])
        f = v3.ease(min(1, (s - e["t"]) / 0.9))
        r = tuple(a + (b - a) * f for a, b in zip(r, goal))
    return r


def board(tl, out, s, cache):
    n = tl.frame_at(s)
    if cache.get("n") != n:
        cache["n"], cache["img"] = n, Image.open(f"{out}/frames/{n:06d}.jpg").convert("RGBA")
    img = cache["img"].copy()
    v3.draw_ripples(img, tl, s)
    cx, cy = tl.cursor_at(s)
    v3.draw_cursor(img, cx * tl.scale, cy * tl.scale, tl.scale)
    x, y, w, h = (v * tl.scale for v in crop_at(tl, s))
    return img.resize((PANE_W, PANE_H), Image.LANCZOS, box=(x, y, x + w, y + h))


def caption_band(frame, tl, s):
    d = ImageDraw.Draw(frame)
    d.rectangle([0, 960, W, H], fill=BAND)
    e = tl.latest("caption", s)
    if not e or not e["text"]:
        return
    alpha = min(1, (s - e["t"]) / 0.25)
    mix = lambda c: tuple(int(BAND[i] + (c[i] - BAND[i]) * alpha) for i in range(3))
    f, kf = sans(34, True), sans(22, True)
    kicker = (e.get("kicker") or "").upper()
    width = f.getlength(e["text"]) + (kf.getlength(kicker) + 24 if kicker else 0)
    x = W // 2 - width // 2
    if kicker:
        d.text((x, 1004), kicker, font=kf, fill=mix(YELLOW))
        x += kf.getlength(kicker) + 24
    else:
        d.rectangle([x - 14, 1000, x - 9, 1040], fill=mix(FROST))
    d.text((x, 994), e["text"], font=f, fill=mix(WHITE))


def render(tl, out, s, cache, sped=False):
    frame = Image.new("RGBA", (W, H), BG + (255,))
    frame.alpha_composite(board(tl, out, s, cache), (BOARD[0], BOARD[1]))
    frame.alpha_composite(terminal(tl, s, cache), (0, 0))
    frame.alpha_composite(editor(tl, s, cache), (0, TERM_H))
    d = ImageDraw.Draw(frame)
    d.line([LEFT, 0, LEFT, 960], fill=BG2, width=2)
    if sped:
        tag, f = ">> sped up", sans(18, True)
        w = f.getlength(tag) + 28
        d.rounded_rectangle([W - w - 18, 916, W - 18, 948], 16, fill=BG1)
        d.text((W - w - 4, 919), tag, font=f, fill=FROST)
    caption_band(frame, tl, s)
    return frame


# ---- Cards --------------------------------------------------------------------------------------
def card(title, lines, kicker):
    img = Image.new("RGBA", (W, H), BG + (255,))
    d = ImageDraw.Draw(img)
    d.rectangle([160, 300, 260, 306], fill=FROST)
    d.text((160, 330), kicker.upper(), font=sans(30, True), fill=FROST)
    d.text((156, 380), title, font=sans(76, True), fill=WHITE)
    y = 520
    for text in lines:
        code = text.startswith(("install", "/plugin", "github"))
        d.text((160, y), text, font=mono(30) if code else sans(34), fill=FG)
        y += 56
    return img


def title_card():
    return card("Your first targets pipeline", [
        "A first-timer and Claude, with tar_board() open beside them:",
        "a real session, on the flights from nycflights13.",
    ], "targets + targetsboard + Claude")


def end_card():
    return card("Try it on your pipeline", [
        "install.packages(\"targetsboard\")",
        "/plugin install targetsboard   (in Claude Code)",
        "github.com/Athospd/targetsboard",
    ], "targetsboard")


def card_frames(img, n, fade_from=None, fade_out=True):
    for i in range(n):
        f = img
        if fade_from is not None and i < 10:
            f = Image.blend(fade_from, img, (i + 1) / 10)
        if fade_out and i >= n - 12:
            f = Image.blend(f, Image.new("RGBA", (W, H), BG + (255,)), (i - (n - 12) + 1) / 12)
        yield f


# ---- The voice, and the beats fitted to it ---------------------------------------------------------
TRIM = ("silenceremove=start_periods=1:start_threshold=-45dB,areverse,"
        "silenceremove=start_periods=1:start_threshold=-45dB,areverse,loudnorm=I=-16:TP=-1.5")


def voice_clips(folder, out):
    """Each clip (01 to 09, any format ffmpeg reads) as out/voice/NN.wav, its
    silences trimmed and its loudness levelled; returns {n: seconds}."""
    dest = pathlib.Path(out, "voice")
    dest.mkdir(exist_ok=True)
    lengths = {}
    for n in range(1, 10):
        src = sorted(p for p in pathlib.Path(folder).glob(f"{n:02d}.*")
                     if p.suffix.lower() in (".wav", ".m4a", ".mp3", ".aac", ".ogg", ".flac"))
        if not src:
            sys.exit(f"no clip {n:02d} in {folder}")
        wav = dest / f"{n:02d}.wav"
        subprocess.run([FF, "-y", "-loglevel", "error", "-i", str(src[0]), "-af", TRIM,
                        "-ar", "48000", "-ac", "1", str(wav)], check=True)
        with wave.open(str(wav)) as w:
            lengths[n] = w.getnframes() / w.getframerate()
    return lengths


# Anchors: in these beats, the first click on the board (Run all) lands on
# this word of the narration (words.py's timings, if there).
ANCHORS = {5: "run", 8: "run"}


def anchor(tl, out, n, idx, samples):
    """The first click's position in the beat's samples, and the anchor word's
    time in its clip; None without a click, the word or words.py's file."""
    path = pathlib.Path(out, "voice", f"{n:02d}.words.json")
    if n not in ANCHORS or not path.exists():
        return None
    words = [w["start"] for w in json.loads(path.read_text(encoding="utf-8"))
             if w["word"].strip(".,!?").lower() == ANCHORS[n]]
    t0, t1 = samples[idx[0]], samples[idx[-1]]
    clicks = [e["t"] for e in tl.of("click") if t0 <= e["t"] <= t1]
    if not words or not clicks:
        return None
    return next(k for k, i in enumerate(idx) if samples[i] >= clicks[0]), words[0]


def plan(tl, lengths, out):
    """The beats: each one's source samples, the frames it gets (split at its
    anchor, if any), and when its clip starts in the video; and when the end
    card starts."""
    samples = tl.samples()
    starts = sorted((e["t"], e["n"]) for e in tl.of("beat"))
    beats, t = [], TITLE
    for k, (t0, n) in enumerate(starts):
        t1 = starts[k + 1][0] if k + 1 < len(starts) else float("inf")
        idx = [i for i, s in enumerate(samples) if (k == 0 or t0 <= s) and s < t1]
        lead = TITLE if n == 1 else 0  # clip 01 starts over the title card
        seconds = max(lengths[n] + 0.9 - lead, len(idx) / FPS / FASTEST, 1.0)
        frames = round(seconds * FPS)
        pieces = [(len(idx), frames)]
        a = anchor(tl, out, n, idx, samples)
        if a:
            src, word = a
            at = round((0.3 + word) * FPS)  # the clip starts 0.3 s into the beat
            rest = max(frames - at, round((len(idx) - src) / FASTEST), FPS)
            pieces, frames = [(src, at), (len(idx) - src, rest)], at + rest
        beats.append({"n": n, "idx": idx, "frames": frames, "pieces": pieces,
                      "voice_at": 0.4 if n == 1 else t + 0.3})
        t += frames / FPS
    # Hold the last frame (the run's counts, the payoff) before the end card.
    beats[-1]["pieces"].append((0, round(FINAL_HOLD * FPS)))
    beats[-1]["frames"] += round(FINAL_HOLD * FPS)
    return samples, beats, t + round(FINAL_HOLD * FPS) / FPS


def mapping(b):
    """Each output frame of beat b: (its source sample, sped up or not)."""
    out, base = [], 0
    for m, n in b["pieces"]:
        for i in range(n):
            out.append((b["idx"][min(len(b["idx"]) - 1, base + int(i * m / max(n, 1)))], m / max(n, 1) > 1.4))
        base += m
    return out


def frames(tl, out, lengths):
    samples, beats, _ = plan(tl, lengths, out)
    title = title_card()
    yield from card_frames(title, int(TITLE * FPS), fade_out=False)
    cache, cuts, last = {}, {}, title
    for b in beats:
        for i, (j, sped) in enumerate(mapping(b)):
            last = render(tl, out, samples[j], cache, sped)
            for c, src in tl.cuts.items():
                if 0 <= j - c < v3.DISSOLVE * FPS:
                    if c not in cuts:
                        cuts[c] = render(tl, out, src, {})
                    last = Image.blend(cuts[c], last, v3.ease((j - c + 1) / (v3.DISSOLVE * FPS)))
            if b["n"] == 1 and i < 10:
                last = Image.blend(title, last, (i + 1) / 11)
            yield last
    yield from card_frames(end_card(), round((lengths[9] + END_PAD) * FPS), fade_from=last)


def voice_track(out, lengths, beats, end_at, total):
    """The clips, each at its beat's start, as one wav."""
    starts = {b["n"]: b["voice_at"] for b in beats}
    starts[9] = end_at + 0.4
    args, filters = [], []
    for n in range(1, 10):
        args += ["-i", str(pathlib.Path(out, "voice", f"{n:02d}.wav"))]
        filters.append(f"[{n - 1}]adelay={int(starts[n] * 1000)}:all=1[a{n}]")
    mix = "".join(f"[a{n}]" for n in range(1, 10)) + f"amix=inputs=9:normalize=0,apad=whole_dur={total:.2f}[v]"
    wav = pathlib.Path(out, "narration.wav")
    subprocess.run([FF, "-y", "-loglevel", "error", *args, "-filter_complex", ";".join(filters + [mix]),
                    "-map", "[v]", "-ar", "48000", "-ac", "2", str(wav)], check=True)
    return wav


def encode(frames, wav, video):
    proc = subprocess.Popen(
        [FF, "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
         "-r", str(FPS), "-i", "-", "-i", str(wav), "-map", "0:v", "-map", "1:a",
         "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p",
         "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", video],
        stdin=subprocess.PIPE)
    n = 0
    for f in frames:
        proc.stdin.write(f.convert("RGB").tobytes())
        n += 1
        if n % 900 == 0:
            print(f"  {n / FPS:5.1f} s", flush=True)
    proc.stdin.close()
    proc.wait()


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    out, voice, video = sys.argv[1:4]
    tl = v3.Timeline(out)
    lengths = voice_clips(voice, out)
    samples, beats, end_at = plan(tl, lengths, out)
    total = end_at + lengths[9] + END_PAD
    for b in beats:
        split = " (anchored)" if len(b["pieces"]) > 1 else ""
        print(f"beat {b['n']}: voice {lengths[b['n']]:5.1f} s, footage {len(b['idx']) / FPS:5.1f} s -> {b['frames'] / FPS:5.1f} s{split}")
    print(f"total {total:.1f} s")
    if "--stills" in sys.argv:
        want = sorted(int(float(a) * FPS) for a in sys.argv[sys.argv.index("--stills") + 1:])
        for i, f in enumerate(frames(tl, out, lengths)):
            if i in want:
                f.convert("RGB").save(f"{out}/still_{i / FPS:05.1f}.png")
            if i >= want[-1]:
                break
        return
    if video != "-":
        encode(frames(tl, out, lengths), voice_track(out, lengths, beats, end_at, total), video)


if __name__ == "__main__":
    main()
