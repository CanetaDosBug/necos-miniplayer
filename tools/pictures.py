#!/usr/bin/env python3
"""Puts together the pictures for the README and the store page from rendered players.

    python3 tools/pictures.py <folder with name.png of every template> <folder with name-000.png frames>

The renders come from the app itself, drawn with the GPU path even without a screen:
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=rhi necos-miniplayer --render skins/x.neco --out x.png --scale 1.5
    … --scale 1 --frames 48 --fps 16
"""
import glob
import os
import re
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SURFACE, INK, DIM = (28, 27, 26), (245, 241, 233), (190, 185, 175)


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


def sheet(renders, out, cols=5, w=300, h=214):
    names = order()
    im = Image.new("RGB", (cols * w + 40, -(-len(names) // cols) * h + 40), SURFACE)
    for i, n in enumerate(names):
        a = fit(Image.open(f"{renders}/{n}.png").convert("RGBA"), w - 30, h - 30)
        im.paste(a, (20 + i % cols * w + (w - a.width) // 2, 20 + i // cols * h + (h - a.height) // 2), a)
    im.save(out, quality=88, optimize=True, progressive=True)


def demo(frames, out, names, cols=3, w=300, h=230):
    count = len(glob.glob(f"{frames}/{names[0]}-*.png"))
    with tempfile.TemporaryDirectory() as tmp:
        for f in range(count):
            im = Image.new("RGB", (cols * w, -(-len(names) // cols) * h), SURFACE)
            for i, n in enumerate(names):
                a = fit(Image.open(f"{frames}/{n}-{f:03d}.png").convert("RGBA"), w - 24, h - 20)
                im.paste(a, (i % cols * w + (w - a.width) // 2, i // cols * h + (h - a.height) // 2), a)
            im.save(f"{tmp}/{f:03d}.png")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "16", "-i", f"{tmp}/%03d.png", "-filter_complex",
                        "split[a][b];[a]palettegen=max_colors=200:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle",
                        out], check=True)


def cover(renders, out):
    """The itch.io cover (630 × 500, drawn at twice that)."""
    W, H = 1260, 1000
    im = Image.new("RGB", (W, H), SURFACE)
    # A shelf: the players stand on one line, at sizes that look right together.
    floor, side, row = 905, 70, []
    for n, height in (("bubblegum", 520), ("clean-card", 455), ("glossy-green", 440)):
        a = Image.open(f"{renders}/{n}.png").convert("RGBA")
        a = a.crop(a.getchannel("A").point(lambda v: 255 if v > 200 else 0).getbbox())
        row.append(a.resize((round(a.width * height / a.height), height), Image.LANCZOS))
    gap = (W - 2 * side - sum(a.width for a in row)) // (len(row) - 1)
    x = side
    for a in row:
        im.paste(a, (x, floor - a.height), a)
        x += a.width + gap
    d = ImageDraw.Draw(im)
    d.line((60, floor + 3, W - 60, floor + 3), fill=(74, 70, 64), width=4)
    icon = Image.open(os.path.join(ROOT, "data/icons/necos-miniplayer-256.png")).convert("RGBA").resize((200, 200), Image.LANCZOS)
    im.paste(icon, (52, 72), icon)
    d.text((280, 84), "Neco's Miniplayer", font=font("Manrope.ttf", 104, 750), fill=INK)
    d.text((284, 218), "Your music, looking however you like", font=font("Manrope.ttf", 45, 500), fill=DIM)
    im.save(out, optimize=True)


if __name__ == "__main__":
    renders, frames = sys.argv[1:3]
    sheet(renders, os.path.join(ROOT, "docs/templates.jpg"))
    demo(frames, os.path.join(ROOT, "docs/demo.gif"), ["cassette", "bubblegum", "synthwave", "calculator", "fluffy-cloud", "matinee"])
    cover(renders, os.path.join(ROOT, "packaging/itch/cover.png"))
