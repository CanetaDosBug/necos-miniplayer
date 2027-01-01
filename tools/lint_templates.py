#!/usr/bin/env python3
"""Checks the built-in players (skins/*.neco) before they ship.

    python3 tools/lint_templates.py [file.neco …]

What a person can't see at a glance, or forgets to look at:
  * sizes: too big for the gallery, too heavy to carry around, pictures far larger than they are shown;
  * reading: text cut by its own box, too small, in a typeface the app doesn't bring along;
  * using: no way to play and pause, click areas too small for a mouse, controls on top of each other
    (also at the smallest and largest size of a player that stretches);
  * being honest: every picture needs its source and licence in tools/players/art/<player>/credits.json,
    and nothing may be loaded from the internet.
How it looks is judged by eye, not here.
"""
import base64
import io
import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAX_W, MAX_H = 390, 264                # what the gallery shows at its real size
TALL_W, TALL_H = 264, 360              # a portrait picture
SLIM_W, SLIM_H = 96, 360               # a strip for the edge of the screen
MAX_KB, MAX_ALL_KB = 260, 4096         # one player, all of them together
MIN_CLICK, MIN_CLICK_SMALLEST = 26, 19 # a button at normal size, and at the player's smallest
MIN_TEXT = 11
# Adwaita comes with the app's own interface, and players people made use the last four.
FONTS = {"", "Adwaita Sans", "Adwaita Mono", "Libre Franklin", "League Gothic", "Libre Caslon Text", "Noto Serif Display", "Chomsky",
         "Courier Prime", "Neco Hand", "Departure Mono", "Bedstead", "Glass Antiqua", "Sue Ellen Francisco", "DSEG7 Classic", "Selawik", "Manrope",
         "VT323", "Comic Neue"}
CONTROLS = {"button", "volume", "progress"}
SOLID = CONTROLS | {"text", "lyrics"}
CREDIT_FIELDS = ("title", "author", "source_url", "licence", "licence_url", "changes")
FREE_LICENCES = re.compile(r"^(CC0|Public domain|OFL|CC BY( |-)[0-9.]+$)", re.I)


def rect(e):
    """The box an element takes on screen; one turned a quarter takes its turned box."""
    x, y, w, h = e["x"], e["y"], e["w"], e["h"]
    if abs(math.sin(math.radians(e.get("rotation") or 0))) > 0.99:
        cx, cy = x + w / 2, y + h / 2
        return cx - h / 2, cy - w / 2, cx + h / 2, cy + w / 2
    return x, y, x + w, y + h


def overlap(a, b, slack=1):
    return min(a[2], b[2]) - max(a[0], b[0]) > slack and min(a[3], b[3]) - max(a[1], b[1]) > slack


def axis(pos, size, total, total2, mode):
    """Same rules as qml/engine/Layout.js: where an element goes when the player is resized."""
    d = total2 - total
    if mode in ("right", "bottom"):
        return pos + d, size
    if mode == "stretch":
        return pos, max(1, size + d)
    if mode == "center":
        return pos + d / 2, size
    if mode == "scale":
        k = total2 / max(1, total)
        return pos * k, max(1, size * k)
    return pos, size


def placed(e, W, H, W2, H2):
    pin = e.get("pin") or {}
    x, w = axis(e["x"], e["w"], W, W2, pin.get("h", "left"))
    y, h = axis(e["y"], e["h"], H, H2, pin.get("v", "top"))
    return dict(e, x=x, y=y, w=w, h=h)


def sizes(skin):
    """The designed size, and the corners of the range of a player that stretches."""
    W, H = skin["canvas"]["width"], skin["canvas"]["height"]
    w = skin.get("window") or {}
    if w.get("resize") != "free":
        return [(W, H)]
    lo = w.get("minWidth", round(W * 0.7)), w.get("minHeight", round(H * 0.7))
    hi = w.get("maxWidth", round(W * 2.5)), w.get("maxHeight", round(H * 2.5))
    return [(W, H)] + sorted({(a, b) for a in (lo[0], hi[0]) for b in (lo[1], hi[1])} - {(W, H)})


def picture_size(uri):
    try:
        from PIL import Image
    except ImportError:
        return None
    if not uri.startswith("data:image") or "svg" in uri[:30]:
        return None
    return Image.open(io.BytesIO(base64.b64decode(uri.split(",", 1)[1]))).size


def action(e):
    p = e.get("props") or {}
    if e["type"] == "progress":
        return "seek" if p.get("interactive", True) else ""     # "" = only a picture of the time: takes no clicks
    return p.get("action", "") if e["type"] == "button" else e["type"]


def never_together(a, b):
    """Two layers that are not on screen at the same time, or that can't be mixed up: one of them
    takes no clicks, or both do the same (a seek bar drawn as a line and a handle)."""
    if a["type"] in CONTROLS and b["type"] in CONTROLS and (action(a) == action(b) or not action(a) or not action(b)):
        return True
    pair = {a.get("show", "always"), b.get("show", "always")}
    return pair in ({"hover", "nothover"}, {"hover", "pausedrest"}, {"playing", "paused"}, {"playing", "pausedrest"}, {"lyrics", "nolyrics"}, {"art", "noart"})


def seen_text(e):
    p = e.get("props") or {}
    return p.get("text", "") if e["type"] == "text" else ""


def lint(path):
    path = Path(path)
    skin = json.loads(path.read_text(encoding="utf-8"))
    out, els = [], skin["elements"]
    W, H = skin["canvas"]["width"], skin["canvas"]["height"]
    if not (W <= MAX_W and H <= MAX_H or W <= TALL_W and H <= TALL_H or W <= SLIM_W and H <= SLIM_H):
        out.append(f"{W}×{H} doesn't fit the gallery ({MAX_W}×{MAX_H}, {TALL_W}×{TALL_H} or {SLIM_W}×{SLIM_H})")
    if path.stat().st_size / 1024 > MAX_KB:
        out.append(f"weighs {path.stat().st_size / 1024:.0f} KB (at most {MAX_KB})")

    # Pictures: used, there, and not much larger than they are shown.
    assets, used = skin.get("assets") or {}, {}
    for e in els:
        for ref in re.findall(r'"asset:([^"]+)"', json.dumps(e)):
            used.setdefault(ref, []).append(e)
    for name in sorted(set(assets) - set(used)):
        out.append(f"picture '{name}' is not used")
    for name, by in used.items():
        if name not in assets:
            out.append(f"picture '{name}' is missing")
            continue
        size = picture_size(assets[name])
        boxes = [e for e in by if e["type"] in ("sticker", "cover", "button")]
        shown = max((max(e["w"], e["h"]) for e in boxes), default=0)
        tiles = any((e.get("props") or {}).get("fit") == "tile" for e in by)
        if size and shown and not tiles and max(size) > shown * 3.2 and size[0] * size[1] > 90000:
            out.append(f"picture '{name}' is {size[0]}×{size[1]} but shown at {shown:g} (2× is enough)")
    if "http://" in json.dumps(els) or "https://" in json.dumps(els):
        out.append("loads something from the internet")
    if any(e["type"] == "html" for e in els):
        out.append("uses an HTML layer (needs a whole browser engine in memory)")

    # What a player is for.
    everything = " ".join(seen_text(e) for e in els)
    lyrics = any(e["type"] == "lyrics" for e in els)
    for field in ("{title}", "{artist}"):
        if field not in everything:
            out.append(f"never shows {field}")
    plays = [e for e in els if (e.get("props") or {}).get("action") == "playpause" or e.get("click") == "playpause"]
    if not plays and not lyrics:
        out.append("has no way to play and pause")
    names = [e["name"] for e in els]
    for n in sorted({n for n in names if names.count(n) > 1}):
        out.append(f"two layers are called '{n}'")

    win = skin.get("window") or {}
    smallest = win.get("minWidth", round(W * 0.6)) / W if win.get("resize") == "scale" else 1
    for e in els:
        p, t = e.get("props") or {}, e["type"]
        for group in ("props", "fx", "react", "anim"):
            if not isinstance(e.get(group, {}), dict):
                out.append(f"'{e['name']}' has a {group} that is not an object ({e[group]!r})")
        if t == "button":
            side = min(e["w"], e["h"])
            if side < MIN_CLICK or side * smallest < MIN_CLICK_SMALLEST:
                out.append(f"'{e['name']}' is {side:g} px to click on, {side * smallest:.0f} at the player's smallest (at least {MIN_CLICK} and {MIN_CLICK_SMALLEST})")
        if t in ("text", "lyrics"):
            size, font = p.get("size", 16 if t == "text" else 18), p.get("font", "")
            if font not in FONTS and not font.startswith("asset:"):
                out.append(f"'{e['name']}' is set in '{font}', which the app doesn't bring along")
            if size < MIN_TEXT:
                out.append(f"'{e['name']}' is {size:g} px (at least {MIN_TEXT})")
        if t == "text" and e["h"] < p.get("size", 16) * 1.15:
            out.append(f"'{e['name']}' is {e['h']:g} px tall for {p.get('size', 16):g} px letters: they get cut")
        if t == "lyrics":
            size = p.get("size", 18)
            other = max(1, size * p.get("otherScale", 0.78))
            around = min(1, p.get("linesBefore", 1)) + min(1, p.get("linesAfter", 1))
            need = math.ceil(size * 1.4) + around * (math.ceil(other * 1.4) + round(size * p.get("lineSpacing", 0.35)))
            if e["h"] + 0.5 < need:
                out.append(f"'{e['name']}' is {e['h']:g} px tall but its lines need {need}")
        if t == "progress" and p.get("knob", True) and p.get("style", "bar") in ("bar", "line", "glow", "wave"):
            knob = max(p.get("thickness", 6) * 2.2, 10) * p.get("knobSize", 1)
            if e["h"] + 0.5 < knob:
                out.append(f"'{e['name']}' is {e['h']:g} px tall but its handle is {knob:.0f}")

    # Nothing may leave the player or run into something else, at any size.
    designed = [rect(e) for e in els]
    meet = {(i, j) for i in range(len(els)) for j in range(i) if overlap(designed[i], designed[j])}
    for k, (W2, H2) in enumerate(sizes(skin)):
        label = "" if k == 0 else f"at {W2:g}×{H2:g}: "
        at = [placed(e, W, H, W2, H2) for e in els]
        shown = [e.get("visible", True) and not (e.get("hideBelowW") and W2 < e["hideBelowW"])
                 and not (e.get("hideBelowH") and H2 < e["hideBelowH"]) for e in els]
        boxes = [rect(e) for e in at]
        for i, e in enumerate(els):
            if not shown[i] or e["type"] not in SOLID:
                continue
            x0, y0, x1, y1 = boxes[i]
            if x0 < -0.5 or y0 < -0.5 or x1 > W2 + 0.5 or y1 > H2 + 0.5:
                out.append(f"{label}'{e['name']}' leaves the player")
            for j in range(i):
                b = els[j]
                if not shown[j] or b["type"] not in SOLID or never_together(e, b) or not overlap(boxes[i], boxes[j]):
                    continue
                if "nolyrics" in (e.get("show"), b.get("show")) and "lyrics" in (e["type"], b["type"]):
                    out.append(f"{label}'{e['name']}' and '{b['name']}' meet when lyrics are off: the words say there how to turn them on")
                both = {e["type"], b["type"]}
                if both <= {"text", "lyrics"} and (i, j) in meet:
                    continue        # two designed layers of the same words (a shadow, a second printing)
                if k == 0 and (both <= CONTROLS) or k > 0 and (i, j) not in meet:
                    out.append(f"{label}'{e['name']}' is on top of '{b['name']}'")

    # Where the pictures come from.
    if path.parent.name == "skins" and assets:
        credits = ROOT / "tools" / "players" / "art" / path.stem / "credits.json"
        rows = json.loads(credits.read_text(encoding="utf-8")) if credits.exists() else []
        if not rows:
            out.append(f"has pictures but no {credits.relative_to(ROOT)}")
        for row in rows:
            for field in CREDIT_FIELDS:
                if not row.get(field):
                    out.append(f"credits: '{row.get('title', '?')}' has no {field}")
            if not FREE_LICENCES.match(row.get("licence", "")):
                out.append(f"credits: '{row.get('title', '?')}' has the licence '{row.get('licence')}', which we can't ship")
    return list(dict.fromkeys(out))


def main():
    files = [Path(f) for f in sys.argv[1:]] or sorted((ROOT / "skins").glob("*.neco"))
    bad = 0
    for f in files:
        problems = lint(f)
        if problems:
            bad += 1
            print(f"{f.stem}:")
            for p in problems:
                print(f"  - {p}")
    total = sum(f.stat().st_size for f in files) / 1024
    if total > MAX_ALL_KB:
        bad += 1
        print(f"all together: {total:.0f} KB (at most {MAX_ALL_KB})")
    print(f"{len(files)} players, {total:.0f} KB, " + ("all clean" if not bad else f"{bad} with problems"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
