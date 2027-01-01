#!/usr/bin/env python3
"""Puts together the pictures for the README and the store page from rendered players.

    python3 tools/pictures.py <folder with name.png of every player> <folder with name-000.png frames>

The renders come from the app itself, drawn with the GPU path even without a screen:
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=rhi necos-miniplayer --render skins/x.neco --out x.png --scale 2
    … --scale 1 --frames 60 --fps 15 (for the players of DEMO)
"""
import glob
import os
import re
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
DEMO = ["cassette", "vu", "sleeve", "teletext", "lyric-sheet", "dusk"]      # the moving ones of the README
SURFACE, INK, DIM = (214, 210, 202), (28, 27, 26), (92, 88, 82)


def font(name, size, weight=None):
    f = ImageFont.truetype(os.path.join(ROOT, "fonts", name), size)
    if weight:
        f.set_variation_by_axes([weight])
    return f


def order():
    with open(os.path.join(ROOT, "tools", "templates.py"), encoding="utf-8") as f:
        return re.findall(r'"([a-z0-9-]+)"', re.search(r"^ORDER = \[(.*?)\]", f.read(), re.S | re.M).group(1))


def fit(im, w, h):
    k = min(w / im.width, h / im.height, 1)
    return im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)


def rows_of(sizes, width, gap):
    """Splits the players, in their order, into rows no wider than `width`: the split that leaves
    the rows most alike in length."""
    n = len(sizes)
    best = [0] + [float("inf")] * n
    cut = [0] * (n + 1)
    for end in range(1, n + 1):
        for start in range(end - 1, -1, -1):
            free = width - sum(w for w, _ in sizes[start:end]) - gap * (end - start - 1)
            if free < 0:
                break
            tall = max(h for _, h in sizes[start:end])
            cost = best[start] + (free / width) ** 2 + sum((tall - h) / tall for _, h in sizes[start:end]) * 0.02
            if cost < best[end]:
                best[end], cut[end] = cost, start
    out, end = [], n
    while end:
        out.append((cut[end], end))
        end = cut[end]
    return out[::-1]


def sheet(renders, out, width=1870, gap=44, edge=56):
    """Every player at the size it has on the screen, all at the same scale."""
    names = order()
    # Drawn at twice that: four pixels make one, so pixel art stays sharp.
    pics = [Image.open(f"{renders}/{n}.png").convert("RGBa").reduce(2).convert("RGBA") for n in names]
    rows = rows_of([p.size for p in pics], width - 2 * edge, gap)
    height = sum(max(p.height for p in pics[a:b]) for a, b in rows) + gap * (len(rows) - 1) + 2 * edge
    im, y = Image.new("RGB", (width, height), SURFACE), edge
    for a, b in rows:
        row = pics[a:b]
        tall = max(p.height for p in row)
        x = (width - sum(p.width for p in row) - gap * (len(row) - 1)) // 2
        for p in row:
            im.paste(p, (x, y + (tall - p.height) // 2), p)
            x += p.width + gap
        y += tall + gap
    im.save(out, quality=90, optimize=True, progressive=True)


def demo(frames, out, names, cols=3, w=414, h=296):
    count = len(glob.glob(f"{frames}/{names[0]}-*.png"))
    with tempfile.TemporaryDirectory() as tmp:
        for f in range(count):
            im = Image.new("RGB", (cols * w, -(-len(names) // cols) * h), SURFACE)
            for i, n in enumerate(names):
                a = fit(Image.open(f"{frames}/{n}-{f:03d}.png").convert("RGBA"), w - 24, h - 20)
                im.paste(a, (i % cols * w + (w - a.width) // 2, i // cols * h + (h - a.height) // 2), a)
            im.save(f"{tmp}/{f:03d}.png")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "15", "-i", f"{tmp}/%03d.png", "-filter_complex",
                        "split[a][b];[a]palettegen=max_colors=200:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle",
                        out], check=True)


def cover(renders, out):
    """The itch.io cover (630 × 500, drawn at twice that)."""
    W, H = 1260, 1000
    im = Image.new("RGB", (W, H), SURFACE)
    # A shelf: the players stand on one line, at sizes that look right together.
    floor, side, row = 905, 64, []
    for n, height in (("window-cat", 440), ("sleeve", 330), ("clock", 212)):
        a = Image.open(f"{renders}/{n}.png").convert("RGBA")
        a = a.crop(a.getchannel("A").point(lambda v: 255 if v > 200 else 0).getbbox())
        row.append(a.resize((round(a.width * height / a.height), height), Image.LANCZOS))
    gap = (W - 2 * side - sum(a.width for a in row)) // (len(row) - 1)
    x = side
    for a in row:
        im.paste(a, (x, floor - a.height), a)
        x += a.width + gap
    d = ImageDraw.Draw(im)
    d.line((60, floor + 3, W - 60, floor + 3), fill=(150, 145, 135), width=4)
    icon = Image.open(os.path.join(ROOT, "data/icons/necos-miniplayer-256.png")).convert("RGBA").resize((200, 200), Image.LANCZOS)
    im.paste(icon, (52, 72), icon)
    d.text((280, 84), "Neco's Miniplayer", font=font("Manrope.ttf", 104, 750), fill=INK)
    d.text((284, 218), "Your music, looking however you like", font=font("Manrope.ttf", 45, 500), fill=DIM)
    im.save(out, optimize=True)


if __name__ == "__main__":
    renders, frames = sys.argv[1:3]
    sheet(renders, os.path.join(ROOT, "docs/templates.jpg"))
    demo(frames, os.path.join(ROOT, "docs/demo.gif"), DEMO)
    cover(renders, os.path.join(ROOT, "packaging/itch/cover.png"))
