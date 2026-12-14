#!/usr/bin/env python3
"""Generates Neco's Miniplayer's built-in templates (skins/*.neco).

    python3 tools/templates.py && python3 tools/lint_templates.py

Layout rules (checked by lint_templates.py): content keeps >= 16 px from its panel's edge (20+
for bumpy shapes like clouds), panels keep 10 px around them for their glow, text boxes are tall
enough for their font, controls never overlap, and canvases fit the gallery at 1:1 (390 × 264).
"""
import json
import os
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "skins")
SANS, MONO, FUN, SERIF = "", "Adwaita Mono", "Fantasque Sans Mono", "Noto Serif"
AUTHOR = "Neco's Miniplayer"

META = ("fx", "react", "anim", "show", "click", "rotation", "opacity", "pin", "hideBelowW", "hideBelowH")


def E(t, name, x, y, w, h, p, o):
    el = {"type": t, "name": name, "x": round(x), "y": round(y), "w": round(w), "h": round(h),
          "rotation": o.get("rotation", 0), "opacity": o.get("opacity", 1), "visible": True, "props": p,
          "fx": o.get("fx") or {}, "react": o.get("react") or {}, "anim": o.get("anim") or {},
          "show": o.get("show", "always"), "click": o.get("click", "none")}
    for k in ("pin", "hideBelowW", "hideBelowH"):
        if o.get(k):
            el[k] = o[k]
    return el


def make(t):
    def f(name, x, y, w, h, *rest, **p):
        o = {k: p.pop(k) for k in list(p) if k in META}
        if t == "text":
            p["text"] = rest[0]
        if t == "sticker":
            p["src"] = rest[0]
        return E(t, name, x, y, w, h, p, o)
    return f


frame, text, cover, progress, viz, sticker, particles, orb, liquid = map(make, ["frame", "text", "cover", "progress", "visualizer", "sticker", "particles", "orb", "liquid"])


def button(name, x, y, s, action, **p):
    o = {k: p.pop(k) for k in list(p) if k in META}
    p["action"] = action
    return E("button", name, x, y, s, s, p, o)


def volume(name, x, y, s, **p):
    o = {k: p.pop(k) for k in list(p) if k in META}
    return E("volume", name, x, y, s, s, p, o)


def controls(x, y, color, play_bg=None, play_color=None, small=28, big=36, gap=6, style="circle", fx=None, show="always", pin=None):
    """previous · play · next. (x, y) = top-left of the row; the row is `big` tall."""
    off = (big - small) / 2
    common = {"show": show}
    if pin:
        common["pin"] = pin
    out = [button("Previous", x, y + off, small, "previous", style="plain", color=color, **common)]
    pp = dict(style=style if play_bg else "plain", color=play_color or color, **common)
    if play_bg:
        pp["bg"] = play_bg
    if fx:
        pp["fx"] = fx
    out.append(button("Play / pause", x + small + gap, y, big, "playpause", **pp))
    out.append(button("Next", x + small + big + 2 * gap, y + off, small, "next", style="plain", color=color, **common))
    return out


def cw(small=28, big=36, gap=6):
    return small * 2 + big + gap * 2


T = []


def skin(id_, name, desc, tags, w, h, els, window=None):
    data = {"format": "necos-miniplayer-skin", "version": 2,
            "meta": {"name": name, "author": AUTHOR, "description": desc, "tags": tags},
            "canvas": {"width": w, "height": h}, "assets": {}, "elements": els}
    if window:
        data["window"] = window
    T.append((id_, data))


# Pins for free-resizing layouts (Figma-like constraints).
STRETCH = {"h": "stretch", "v": "stretch"}
LEFT_MID = {"h": "left", "v": "center"}
FILL_X = {"h": "stretch", "v": "center"}
RIGHT_MID = {"h": "right", "v": "center"}
CENTER_MID = {"h": "center", "v": "center"}


def sun_path(gaps, size=100):
    """A disc cut into horizontal slices (the classic striped 80s sun). gaps = [(y0, y1), …] in 0..size."""
    r = size / 2
    edges = [0.0] + [g for pair in gaps for g in pair] + [float(size)]

    def half(y):
        return max(0.0, r * r - (y - r) ** 2) ** 0.5

    d = []
    for a, b in zip(edges[0::2], edges[1::2]):
        xa, xb = half(a), half(b)
        d.append("M%.2f %.2f H%.2f A%g %g 0 0 1 %.2f %.2f H%.2f A%g %g 0 0 1 %.2f %.2f Z" %
                 (r - xa, a, r + xa, r, r, r + xb, b, r - xb, r, r, r - xa, a))
    return " ".join(d)


# =============================================================================================
# Landscape players. The standard card: panel 10 px inside the canvas, the art as far from the
# panel's edge as it is from its top and bottom, the text column top-aligned with the art and the
# control row bottom-aligned with it. Bumpy outlines (clouds, scallops, waves, tickets) measure
# from their valleys, not from their box.
# =============================================================================================

# 1 ─ Fluffy Cloud ──────────────────────────────────────────────────────────────────────────
skin("fluffy-cloud", "Fluffy Cloud", "A pink cloud with a kitty wagging its tail on top. Click the kitty to pause.",
     ["cute"], 380, 204, [
    frame("Cloud", 10, 50, 360, 144, shape="cloud", bump=14, fillType="linear", angle=180, fill="#fffff8fc", fill2="#ffffe4f1",
          stroke="#ffffb3d1", strokeWidth=3, fx={"glow": 0.35, "glowColor": "#66ff9ec7", "shadowY": 4}),
    particles("Hearts", 30, 22, 320, 160, kind="hearts", color="#ffff9ec7", direction="up", rate=1, size=11, speed=22, beatBurst=True, burstCount=2),
    cover("Album art", 40, 80, 84, 84, shape="circle", spin=True, spinSeconds=9, hole=True, holeSize=0.14, holeColor="#fffff8fc",
          placeholder="#ffffa8cc", borderWidth=3, borderColor="#ffffffff", react={"source": "bass", "scale": 0.05}),
    text("Title", 140, 79, 200, 21, "{title}", size=16, weight="700", color="#ff5b4167"),
    text("Artist", 140, 100, 200, 17, "{artist}", size=12, color="#ffae7f9c"),
    progress("Progress", 140, 122, 200, 11, style="bar", thickness=5, color="#ffff8fc7", color2="#ffc49bff", track="#30ff8fc7", knob=True,
             knobColor="#ffffffff"),
    *controls(140, 137, "#ffc58fb0", play_bg="#ffff8fc7", play_color="#ffffffff", small=24, big=28, fx={"glow": 0.3, "glowColor": "#88ff8fc7"}),
    viz("Little bars", 276, 140, 60, 24, style="bars", bands=7, color="#ffffb3d1", color2="#ffc49bff", gap=0.35, roundness=1),
    sticker("Kitty", 268, 2, 62, 60, "builtin:cat", color="#ffffd8b0", color2="#ffff8fab", beatSync=True, click="playpause"),
], window={"songChange": "pulse"})

# 2 ─ Neon HUD (its own window buttons: no extra ones on top) ───────────────────────────────
C1, C2 = "#ff00f0ff", "#ffff2bd6"
skin("neon-hud", "Neon HUD", "A sci-fi panel with a spinning neon border that glows with the bass.",
     ["futuristic"], 388, 156, [
    frame("Panel", 10, 10, 368, 136, shape="tech", radius=24, fillType="linear", angle=135, fill="#f2090d18", fill2="#f2170f36",
          strokeType="conic", stroke=C1, stroke2=C2, stroke3="#ff7c3aed", strokeWidth=2.5, strokeSpin=4,
          fx={"glow": 0.45, "glowColor": "#9900f0ff"}, react={"source": "bass", "glow": 0.5}),
    viz("Background spectrum", 134, 28, 224, 96, style="mirror", bands=44, color="#2200f0ff", color2="#38ff2bd6", gap=0.45, roundness=0.4),
    cover("Album art", 30, 34, 88, 88, shape="rounded", radius=0, borderWidth=2, borderColor=C2, placeholder="#ff2a1650",
          fx={"glow": 0.4, "glowColor": "#ccff2bd6"}),
    text("Title", 134, 32, 224, 22, "{title}", font=MONO, size=16, weight="700", uppercase=True, spacing=1.5, color=C1,
         fx={"glow": 0.2, "glowColor": "#aa00f0ff"}),
    text("Artist", 134, 54, 224, 18, "{artist}", font=MONO, size=12, uppercase=True, spacing=1, color=C2),
    progress("Progress", 134, 78, 170, 12, style="glow", thickness=3, color=C1, color2=C2, track="#2600f0ff", knob=False),
    text("Time", 310, 75, 48, 18, "{position}", font=MONO, size=10, align="right", color="#9900f0ff", overflow="elide"),
    button("Previous", 134, 96, 26, "previous", style="outline", color=C1, activeColor=C2),
    button("Play / pause", 166, 94, 30, "playpause", style="outline", color=C1, activeColor=C2, fx={"glow": 0.3, "glowColor": "#cc00f0ff"}),
    button("Next", 202, 96, 26, "next", style="outline", color=C1, activeColor=C2),
    button("Shuffle", 238, 96, 26, "shuffle", style="plain", color="#8800f0ff", activeColor=C2),
    button("Repeat", 268, 96, 26, "repeat", style="plain", color="#8800f0ff", activeColor=C2),
    button("Like", 298, 96, 26, "like", style="plain", color="#8800f0ff", activeColor=C2),
    volume("Volume", 330, 95, 28, color=C1, bg="#33000000", fillColor=C1, track="#3300f0ff", length=120),
])

# 3 ─ Living Cover (free resize) ────────────────────────────────────────────────────────────
skin("living-cover", "Living Cover", "The background is the blurred album art, and every color follows the song. Resize it freely.",
     ["minimal", "chill"], 388, 164, [
    frame("Album-art background", 10, 10, 368, 144, shape="rect", radius=30, fillType="cover", fillBlur=0.85, fillDim=0.38,
          stroke="auto:light/30", strokeWidth=1, fx={"glow": 0.45, "glowColor": "#aa000000", "shadowY": 6}, pin=STRETCH),
    progress("Progress ring", 30, 30, 104, 104, style="ring", thickness=4, color="auto:main", track="auto:light/18", knob=False, pin=LEFT_MID),
    cover("Album art", 40, 40, 84, 84, shape="circle", spin=True, spinSeconds=12, placeholder="auto:main",
          fx={"glow": 0.4, "glowColor": "auto:dark/90"}, pin=LEFT_MID),
    text("Title", 150, 28, 208, 24, "{title}", size=18, weight="700", color="#ffffffff", pin=FILL_X),
    text("Artist", 150, 52, 208, 18, "{artist}", size=13, color="auto:light/85", pin=FILL_X),
    viz("Wave", 150, 76, 208, 22, style="wave", bands=40, color="auto:main", color2="auto:second", lineWidth=2, fill=True, pin=FILL_X),
    text("Time", 150, 111, 70, 18, "{position} / {duration}", size=11, color="auto:light/70", overflow="elide", pin=LEFT_MID, hideBelowW=386),
    *controls(226, 104, "auto:light", play_bg="auto:main", play_color="auto:text", small=26, big=32,
              fx={"glow": 0.35, "glowColor": "auto:main/80"}, pin=RIGHT_MID),
    volume("Volume", 330, 106, 28, color="auto:light", bg="#33000000", fillColor="auto:main", track="auto:light/25", length=120, pin=RIGHT_MID),
], window={"resize": "free", "minWidth": 330, "maxWidth": 720, "minHeight": 144, "maxHeight": 220})

# 4 ─ Bass Orb ──────────────────────────────────────────────────────────────────────────────
skin("bass-orb", "Bass Orb", "A ball that pulses with the bass and sends out a wave on every beat, ringed by light rays.",
     ["futuristic"], 388, 196, [
    frame("Panel", 10, 10, 368, 176, shape="rect", radius=36, fillType="radial", fill="#f2241640", fill2="#f20b0716",
          stroke="#338b5cf6", strokeWidth=1.5, fx={"glow": 0.35, "glowColor": "#998b5cf6"}),
    viz("Rays", 20, 20, 156, 156, style="radial", bands=36, innerRadius=0.56, color="#ff8b5cf6", color2="#ff22d3ee", gap=0.45, roundness=1, gain=1.1),
    orb("Orb", 40, 40, 116, 116, color="#ffffd1f7", color2="#ff7c3aed", pulse=0.12, rippleSize=1.45, rippleColor="#ccffffff", rippleWidth=2,
        showCover=True, spinCover=True, fx={"glow": 0.4, "glowColor": "#cc8b5cf6"}),
    text("Title", 196, 44, 166, 24, "{title}", size=17, weight="700", color="#ffffffff"),
    text("Artist", 196, 68, 166, 18, "{artist}", size=12, color="#ffc8b6ff"),
    progress("Progress", 196, 96, 166, 12, style="wave", thickness=5, color="#ff22d3ee", track="#2622d3ee", knob=False),
    *controls(227, 116, "#ffd9ccff", play_bg="#ff7c3aed", play_color="#ffffffff", fx={"glow": 0.35, "glowColor": "#cc8b5cf6"}),
])

# 5 ─ Prism (free resize) ───────────────────────────────────────────────────────────────────
skin("prism", "Prism", "A rainbow border that keeps turning, with a rainbow spectrum to match. Resize it freely.",
     ["futuristic"], 388, 156, [
    frame("Panel", 10, 10, 368, 136, shape="rect", radius=26, fillType="linear", angle=160, fill="#f5121019", fill2="#f51b1726",
          strokeType="conic", stroke="#ffff5e7e", stroke2="#ff5effc0", stroke3="#ff6e7bff", strokeWidth=3, strokeSpin=3.5,
          fx={"glow": 0.5, "glowColor": "#77c08bff"}, pin=STRETCH),
    cover("Album art", 32, 32, 92, 92, shape="rounded", radius=18, placeholder="#ff3a2f5a", pin=LEFT_MID),
    text("Title", 140, 30, 216, 24, "{title}", size=17, weight="700", color="#ffffffff", pin=FILL_X),
    text("Artist", 140, 54, 216, 18, "{artist}", size=12, color="#ffbab4d6", pin=FILL_X),
    progress("Progress", 140, 78, 216, 12, style="bar", thickness=5, color="#ffff5e7e", color2="#ff6e7bff", track="#22ffffff", knob=True, pin=FILL_X),
    *controls(140, 94, "#ffe8e4f5", play_bg="#ffffffff", play_color="#ff1b1726", small=26, big=32, pin=LEFT_MID),
    viz("Rainbow spectrum", 248, 96, 68, 28, style="bars", bands=10, rainbow=True, gap=0.35, roundness=1, pin=FILL_X, hideBelowW=350),
    volume("Volume", 328, 96, 28, color="#ffe8e4f5", bg="#26ffffff", fillColor="#ff5effc0", track="#22ffffff", length=110, pin=RIGHT_MID),
], window={"resize": "free", "minWidth": 330, "maxWidth": 700, "minHeight": 136, "maxHeight": 200})

# 6 ─ Frosted Glass (free resize) ───────────────────────────────────────────────────────────
skin("frosted-glass", "Frosted Glass", "Real frosted glass on KDE Plasma. It doesn't listen to the audio, so it barely uses any CPU.",
     ["minimal"], 360, 112, [
    frame("Glass", 10, 10, 340, 92, shape="rect", radius=24, fillType="linear", angle=180, fill="#5c2a2a36", fill2="#5c16161e",
          stroke="#40ffffff", strokeWidth=1, blurBehind=True, fx={"glow": 0.35, "glowColor": "#88000000", "shadowY": 5}, pin=STRETCH),
    cover("Album art", 26, 26, 60, 60, shape="rounded", radius=14, placeholder="#ff4b4b5a", pin=LEFT_MID),
    text("Title", 100, 28, 136, 20, "{title}", size=14, weight="700", color="#ffffffff", pin=FILL_X),
    text("Artist", 100, 48, 136, 17, "{artist}", size=12, color="#b8ffffff", pin=FILL_X),
    progress("Progress", 100, 74, 234, 8, style="line", thickness=4, color="#ffffffff", color2="#ffffffff", track="#30ffffff", knob=False, pin=FILL_X),
    button("Previous", 248, 44, 24, "previous", style="plain", color="#ccffffff", iconScale=0.8, pin=RIGHT_MID),
    button("Play / pause", 276, 41, 30, "playpause", style="plain", color="#ffffffff", iconScale=0.85, pin=RIGHT_MID),
    button("Next", 310, 44, 24, "next", style="plain", color="#ccffffff", iconScale=0.8, pin=RIGHT_MID),
], window={"resize": "free", "minWidth": 290, "maxWidth": 640, "minHeight": 92, "maxHeight": 140})

# 7 ─ Vinyl Deck ────────────────────────────────────────────────────────────────────────────
skin("vinyl-deck", "Vinyl Deck", "A record player in warm wood: the album art spins as the label, at 33 rpm.",
     ["retro", "chill"], 388, 168, [
    frame("Plinth", 10, 10, 368, 148, shape="rect", radius=18, fillType="linear", angle=160, fill="#ff3a271b", fill2="#ff1f150e",
          stroke="#ff5a4030", strokeWidth=1.5, fx={"glow": 0.4, "glowColor": "#99000000", "shadowY": 5}),
    frame("Platter", 28, 24, 120, 120, shape="circle", fillType="radial", fill="#ff2c2c31", fill2="#ff0c0c0e", stroke="#ff47474f", strokeWidth=1.5),
    frame("Grooves", 38, 34, 100, 100, shape="circle", fillType="none", stroke="#1effffff", strokeWidth=1),
    frame("Grooves 2", 48, 44, 80, 80, shape="circle", fillType="none", stroke="#16ffffff", strokeWidth=1),
    cover("Record label", 62, 58, 52, 52, shape="circle", spin=True, spinSeconds=1.8, hole=True, holeSize=0.14, holeColor="#ff141414", placeholder="#ffd9a46b"),
    frame("Tonearm", 140, 30, 5, 84, shape="rect", radius=9999, fillType="linear", angle=90, fill="#ffd8d8de", fill2="#ff8d8d96",
          strokeType="none", rotation=22),
    frame("Pivot", 146, 24, 16, 16, shape="circle", fillType="radial", fill="#ffeeeeef", fill2="#ff7a7a84", strokeType="none"),
    text("Title", 174, 31, 188, 26, "{title}", font=SERIF, size=18, weight="700", color="#fff6e8d6"),
    text("Artist", 174, 57, 188, 18, "{artist}", font=SERIF, size=13, italic=True, color="#ffcfae8c"),
    progress("Progress", 174, 85, 188, 10, style="bar", thickness=4, color="#ffd9a46b", color2="#fff0c48a", track="#26f6e8d6", knob=True,
             knobColor="#fff6e8d6"),
    button("Like", 174, 108, 26, "like", style="plain", color="#ffcfae8c", activeColor="#ffff8f8f"),
    *controls(220, 105, "#ffe6cfb3", play_bg="#ffd9a46b", play_color="#ff2a1b11", small=26, big=32),
    volume("Volume", 334, 107, 28, color="#ffe6cfb3", bg="#33000000", fillColor="#ffd9a46b", track="#33f6e8d6", length=100),
])

# 8 ─ Cassette ──────────────────────────────────────────────────────────────────────────────
skin("cassette", "Cassette", "A mixtape with a handwritten label. The reels turn while the music plays.",
     ["retro", "cute"], 380, 188, [
    frame("Cassette", 10, 10, 360, 168, shape="rect", radius=18, fillType="linear", angle=180, fill="#ff3d3654", fill2="#ff2a2540",
          stroke="#ff58507a", strokeWidth=2, fx={"glow": 0.35, "glowColor": "#88000000", "shadowY": 5}),
    frame("Screws", 18, 18, 344, 152, shape="rect", radius=12, fillType="none", stroke="#1affffff", strokeWidth=1, dash="dotted"),
    frame("Label", 30, 24, 320, 64, shape="rect", radius=10, fillType="solid", fill="#fffff3dc", strokeType="none"),
    frame("Label stripe", 30, 72, 320, 6, shape="rect", radius=0, fillType="linear", angle=90, fill="#ffff8fab", fill2="#ffb07cff", strokeType="none"),
    text("Title", 44, 30, 292, 24, "{title}", font=FUN, size=18, color="#ff3b2f4f"),
    text("Artist", 44, 52, 292, 18, "{artist}", font=FUN, size=13, color="#ff8a7397"),
    frame("Tape window", 92, 96, 196, 48, shape="rect", radius=24, fillType="solid", fill="#ff19162a", stroke="#ff5d5680", strokeWidth=2),
    frame("Left tape", 102, 102, 36, 36, shape="circle", fillType="radial", fill="#ff5a3d33", fill2="#ff2e1f1a", stroke="#ff7a5a4a", strokeWidth=1),
    frame("Left hub", 111, 111, 18, 18, shape="circle", fillType="solid", fill="#fff3eef8", strokeType="none"),
    frame("Left teeth", 114, 114, 12, 12, shape="star", sides=6, inner=0.45, fillType="solid", fill="#ff3d3654", strokeType="none",
          anim={"type": "spin", "speed": 0.45}),
    frame("Right tape", 242, 102, 36, 36, shape="circle", fillType="radial", fill="#ff5a3d33", fill2="#ff2e1f1a", stroke="#ff7a5a4a", strokeWidth=1),
    frame("Right hub", 251, 111, 18, 18, shape="circle", fillType="solid", fill="#fff3eef8", strokeType="none"),
    frame("Right teeth", 254, 114, 12, 12, shape="star", sides=6, inner=0.45, fillType="solid", fill="#ff3d3654", strokeType="none",
          anim={"type": "spin", "speed": 0.45}),
    button("Play / pause", 173, 103, 34, "playpause", style="circle", bg="#ffff8fab", color="#ffffffff", fx={"glow": 0.3, "glowColor": "#88ff8fab"}),
    button("Previous", 50, 107, 26, "previous", style="plain", color="#ffd8cfee"),
    button("Next", 304, 107, 26, "next", style="plain", color="#ffd8cfee"),
    progress("Progress", 40, 152, 300, 8, style="line", thickness=4, color="#ffff8fab", color2="#ffb07cff", track="#22ffffff", knob=False),
])

# 9 ─ Synthwave ─────────────────────────────────────────────────────────────────────────────
# The sun is cut into real slices (the sky shows through), and half of it has set behind the ground.
def synth_grid(w, h, r, inset=2.0):
    """Perspective grid lines clipped to a box whose bottom corners are rounded by r."""
    def inside(x, y):
        if y < 0 or y > h - inset:
            return False
        lo, hi = inset, w - inset
        if y > h - r:  # in the rounded corners
            dx = r - ((r - inset) ** 2 - (y - (h - r)) ** 2) ** 0.5 if (r - inset) ** 2 >= (y - (h - r)) ** 2 else r
            lo, hi = max(lo, dx), min(hi, w - dx)
        return lo <= x <= hi

    def clip(x0, y0, x1, y1):
        pts = [(x0 + (x1 - x0) * t / 400, y0 + (y1 - y0) * t / 400) for t in range(401)]
        ins = [q for q in pts if inside(*q)]
        return (ins[0], ins[-1]) if len(ins) > 1 else None

    segs = [clip(0, y, w, y) for y in (h * 0.09, h * 0.24, h * 0.45, h * 0.78)]
    segs += [clip(w / 2 + i * 16, 0, w / 2 + i * 60, h) for i in range(-11, 12)]
    return " ".join("M%.1f %.1f L%.1f %.1f" % (a[0], a[1], b[0], b[1]) for a, b in filter(None, segs))
skin("synthwave", "Synthwave", "An 80s sunset: magenta skies, a sliced sun setting behind a glowing grid.",
     ["retro", "futuristic"], 388, 176, [
    frame("Sky", 10, 10, 368, 156, shape="rect", radius=20, fillType="linear", angle=180, fill="#ff170a2e", fill2="#ff4a1259",
          fill3="#ffa8295f", stroke="#55ff4fd8", strokeWidth=1.5, fx={"glow": 0.4, "glowColor": "#99ff4fd8"}),
    frame("Sun", 282, 60, 80, 80, shape="custom", path=sun_path([(56, 60), (66, 71), (76, 82.5), (87, 94)]), viewBox="0 0 100 100",
          fillType="linear", angle=180, fill="#ffffe066", fill2="#ffff4f8b", strokeType="none",
          fx={"glow": 0.5, "glowColor": "#aaff7a59"}, react={"source": "bass", "scale": 0.04}),
    frame("Ground", 10, 132, 368, 34, shape="rect", radius=20, corners=[0, 0, 20, 20], fillType="linear", angle=180,
          fill="#ff2a0a3d", fill2="#ff12041f", strokeType="none"),
    frame("Grid", 10, 133, 368, 33, shape="custom", path=synth_grid(368, 33, 20), viewBox="0 0 368 33", fillType="none",
          stroke="#66ff4fd8", strokeWidth=1),
    frame("Horizon", 10, 131, 368, 2, shape="rect", radius=0, fillType="solid", fill="#ffff4fd8", strokeType="none",
          fx={"glow": 0.6, "glowColor": "#ffff4fd8"}, react={"source": "bass", "glow": 0.4}),
    cover("Album art", 30, 31, 80, 80, shape="rounded", radius=0, borderWidth=2, borderColor="#ffff4fd8", placeholder="#ff3d1659",
          fx={"glow": 0.45, "glowColor": "#ccff4fd8"}),
    text("Title", 126, 27, 146, 23, "{title}", size=18, weight="900", italic=True, uppercase=True, color="#fffff0fa",
         fx={"glow": 0.35, "glowColor": "#ccff4fd8"}),
    text("Artist", 126, 50, 146, 17, "{artist}", size=12, uppercase=True, spacing=1.5, color="#ff5ff2ff"),
    progress("Progress", 126, 73, 146, 8, style="glow", thickness=3, color="#ff5ff2ff", color2="#ffff4fd8", track="#2a5ff2ff", knob=False),
    *controls(126, 87, "#ffffd6f5", play_bg="#ffff4fd8", play_color="#ffffffff", small=24, big=28, fx={"glow": 0.4, "glowColor": "#ccff4fd8"}),
    button("Like", 238, 89, 24, "like", style="plain", color="#ffffd6f5", activeColor="#ffff4fd8"),
])

# 10 ─ Aurora ───────────────────────────────────────────────────────────────────────────────
skin("aurora", "Aurora", "Northern lights in a living blob that ripples with the music around a dark glass panel.",
     ["chill", "futuristic"], 388, 188, [
    frame("Aurora", 8, 8, 372, 172, shape="blob", liquid=True, wobble=0.7, fillType="conic", fill="#e61de9b6", fill2="#e67c4dff",
          fill3="#e600b0ff", spin=14, strokeType="none", fx={"glow": 0.45, "glowColor": "#881de9b6"}),
    frame("Panel", 34, 30, 320, 128, shape="rect", radius=26, fillType="solid", fill="#d90a0f1e", stroke="#33ffffff", strokeWidth=1),
    cover("Album art", 52, 52, 84, 84, shape="circle", placeholder="#ff1d6f8f", borderWidth=2, borderColor="#661de9b6"),
    text("Title", 152, 48, 184, 22, "{title}", size=16, weight="700", color="#ffffffff"),
    text("Artist", 152, 70, 184, 18, "{artist}", size=12, color="#ffa8fff0"),
    progress("Progress", 152, 94, 184, 10, style="glow", thickness=3, color="#ff1de9b6", color2="#ff7c4dff", track="#221de9b6", knob=False),
    *controls(152, 110, "#ffd6fff7", play_bg="#ff1de9b6", play_color="#ff06231e", small=26, big=30),
    button("Like", 310, 112, 26, "like", style="plain", color="#ffd6fff7", activeColor="#ff1de9b6"),
])

# 11 ─ Bare Text (free width) ───────────────────────────────────────────────────────────────
SHADOW = {"glow": 0.35, "glowColor": "#cc000000", "shadowY": 1}
skin("bare-text", "Bare Text", "No box at all: just the song over your wallpaper. Controls appear on hover; drag the edge to widen it.",
     ["minimal"], 360, 100, [
    text("Title", 14, 10, 332, 30, "{title}", size=22, weight="700", color="#ffffffff", fx=SHADOW, pin=FILL_X),
    text("Artist", 14, 40, 332, 20, "{artist}", size=14, color="#ebffffff", fx=SHADOW, pin=FILL_X),
    progress("Progress", 14, 72, 220, 8, style="line", thickness=3, color="#ffffffff", color2="#ffffffff", track="#40ffffff", knob=False,
             fx=SHADOW, pin=FILL_X),
    button("Previous", 252, 63, 26, "previous", style="plain", color="#ffffffff", fx=SHADOW, show="hover", pin=RIGHT_MID),
    button("Play / pause", 284, 61, 30, "playpause", style="plain", color="#ffffffff", fx=SHADOW, show="hover", pin=RIGHT_MID),
    button("Next", 320, 63, 26, "next", style="plain", color="#ffffffff", fx=SHADOW, show="hover", pin=RIGHT_MID),
], window={"resize": "free", "minWidth": 240, "maxWidth": 720, "minHeight": 100, "maxHeight": 100})

# 12 ─ Bubblegum ────────────────────────────────────────────────────────────────────────────
skin("bubblegum", "Bubblegum", "Y2K bubble pop: a pink-to-lilac capsule, a gum bubble that wobbles with the bass, twinkling stars.",
     ["cute", "retro"], 380, 168, [
    frame("Bubble", 10, 16, 360, 136, shape="rect", radius=9999, fillType="linear", angle=120, fill="#ffff9ad5", fill2="#ffa5b4fc",
          stroke="#ffffffff", strokeWidth=3, fx={"glow": 0.4, "glowColor": "#88ff9ad5", "shadowY": 4}),
    frame("Gum bubble", 24, 30, 108, 108, shape="morph", morphForms="bubbly", morphTrigger="beat", wobble=0.45, fillType="radial",
          fill="#59ffffff", fill2="#1fffffff", stroke="#ccffffff", strokeWidth=2),
    sticker("Star", 24, 4, 24, 24, "builtin:sparkle", color="#ffffffff", anim={"type": "pulse", "speed": 0.7, "amount": 2}),
    sticker("Star 2", 340, 132, 20, 20, "builtin:sparkle", color="#ffffffff", anim={"type": "pulse", "speed": 0.9, "amount": 2}),
    sticker("Star 3", 322, 8, 14, 14, "builtin:sparkle", color="#fffff4b3", anim={"type": "pulse", "speed": 1.1, "amount": 2}),
    cover("Album art", 36, 42, 84, 84, shape="circle", borderWidth=3, borderColor="#ffffffff", placeholder="#ffffb3e0"),
    text("Title", 136, 35, 190, 24, "{title}", size=17, weight="900", color="#ffffffff", fx={"glow": 0.3, "glowColor": "#88b03a7a"}),
    text("Artist", 136, 59, 190, 18, "{artist}", size=12, weight="600", color="#f2ffffff", fx={"glow": 0.25, "glowColor": "#77b03a7a"}),
    progress("Progress", 136, 83, 190, 12, style="bar", thickness=6, color="#ffffffff", color2="#ffffffff", track="#40ffffff", knob=False),
    *controls(136, 101, "#ffffffff", play_bg="#ffffffff", play_color="#ffff6fb5", small=26, big=32),
    button("Like", 306, 104, 26, "like", style="plain", color="#ffffffff", activeColor="#ffffffff"),
], window={"songChange": "pulse"})

# 13 ─ Clean Card (free resize) ─────────────────────────────────────────────────────────────
INK = "#ff1d1b24"
skin("clean-card", "Clean Card", "A crisp light widget, at home on bright wallpapers. Resize it freely.",
     ["minimal"], 364, 136, [
    frame("Card", 10, 10, 344, 116, shape="rect", radius=22, fillType="solid", fill="#fffcfcfd", stroke="#ffe6e3ec", strokeWidth=1,
          fx={"glow": 0.3, "glowColor": "#40000000", "shadowY": 4}, pin=STRETCH),
    cover("Album art", 26, 26, 84, 84, shape="rounded", radius=16, placeholder="#ffb4aacd", pin=LEFT_MID),
    text("Title", 124, 26, 214, 21, "{title}", size=15, weight="600", color=INK, pin=FILL_X),
    text("Artist", 124, 47, 214, 17, "{artist}", size=12, color="#ff77738a", pin=FILL_X),
    progress("Progress", 124, 68, 214, 10, style="bar", thickness=4, color=INK, color2=INK, track="#1a1d1b24", knob=True, knobColor=INK, pin=FILL_X),
    text("Time", 124, 88, 56, 18, "{position}", size=10, color="#ff9c98ab", overflow="elide", pin=LEFT_MID, hideBelowW=362),
    *controls(187, 82, INK, play_bg=INK, play_color="#ffffffff", small=24, big=28, pin=CENTER_MID),
    volume("Volume", 312, 83, 26, color=INK, bg="#0f1d1b24", fillColor=INK, track="#1f1d1b24", length=110, pin=RIGHT_MID),
], window={"resize": "free", "minWidth": 300, "maxWidth": 640, "minHeight": 116, "maxHeight": 180})

# 14 ─ Cyber Glitch ─────────────────────────────────────────────────────────────────────────
G1, G2 = "#ff00ff9c", "#ffff2a6d"
skin("cyber-glitch", "Cyber Glitch", "Targeting brackets, an oscilloscope, and a title that flickers with the highs.",
     ["futuristic"], 388, 156, [
    frame("Backdrop", 10, 10, 368, 136, shape="rect", radius=0, fillType="solid", fill="#eb05080a", strokeType="none"),
    frame("Brackets", 10, 10, 368, 136, shape="brackets", radius=20, fillType="none", stroke=G1, strokeWidth=3,
          fx={"glow": 0.4, "glowColor": "#9900ff9c"}),
    viz("Scope", 132, 92, 228, 34, style="scope", color="#4400ff9c", color2="#44ff2a6d", lineWidth=1.5, gain=0.7),
    cover("Album art", 28, 34, 88, 88, shape="rounded", radius=0, borderWidth=2, borderColor=G2, placeholder="#ff2a0d1a",
          fx={"glow": 0.35, "glowColor": "#ccff2a6d"}),
    text("Title", 132, 32, 228, 22, "{title}", font=MONO, size=15, weight="700", uppercase=True, spacing=1, color=G1,
         react={"source": "treble", "opacity": 0.35}),
    text("Artist", 132, 54, 228, 18, "{artist}", font=MONO, size=12, color=G2),
    progress("Progress", 132, 78, 170, 10, style="segments", thickness=8, color=G1, track="#2200ff9c"),
    text("Clock", 308, 75, 52, 16, "{time}", font=MONO, size=10, align="right", color="#8800ff9c", overflow="elide"),
    button("Previous", 132, 96, 26, "previous", style="outline", color=G1, activeColor=G2),
    button("Play / pause", 164, 94, 30, "playpause", style="outline", color=G2, activeColor=G2, fx={"glow": 0.35, "glowColor": "#ccff2a6d"}),
    button("Next", 200, 96, 26, "next", style="outline", color=G1, activeColor=G2),
    button("Shuffle", 236, 96, 26, "shuffle", style="plain", color="#8800ff9c", activeColor=G2),
    button("Like", 266, 96, 26, "like", style="plain", color="#8800ff9c", activeColor=G2),
    volume("Volume", 332, 95, 28, color=G1, bg="#2200ff9c", fillColor=G1, track="#3300ff9c", length=110),
])

# 15 ─ Lofi Café ────────────────────────────────────────────────────────────────────────────
skin("lofi-cafe", "Lofi Café", "A paper ticket in coffee tones, with a café cat keeping you company.",
     ["chill", "cute"], 388, 168, [
    frame("Ticket", 10, 12, 368, 144, shape="ticket", radius=16, bump=10, fillType="linear", angle=180, fill="#fff7ecdc", fill2="#ffeedcc4",
          stroke="#ffcfb08a", strokeWidth=1.5, fx={"glow": 0.3, "glowColor": "#55000000", "shadowY": 4}),
    frame("Perforation", 132, 26, 4, 116, shape="custom", path="M2 0 V100", viewBox="0 0 4 100", fillType="none", stroke="#ffcfb08a",
          strokeWidth=1.5, dash="dashed"),
    cover("Album art", 34, 40, 88, 88, shape="rounded", radius=14, placeholder="#ffc9a27e"),
    text("Title", 148, 35, 206, 24, "{title}", font=SERIF, size=17, weight="700", color="#ff5b3a24"),
    text("Artist", 148, 59, 206, 18, "{artist}", font=SERIF, size=13, italic=True, color="#ff9a7556"),
    progress("Progress", 148, 85, 140, 10, style="dots", thickness=6, color="#ffa0673c", track="#33a0673c"),
    *controls(148, 101, "#ff8a5a36", play_bg="#ff8a5a36", play_color="#fff7ecdc", small=26, big=32, style="rounded"),
    sticker("Café cat", 298, 92, 56, 52, "builtin:cat", color="#ffc9a27e", color2="#fff2b8a0", speed=0.6, beatSync=True, click="playpause"),
])

# 16 ─ Matcha ───────────────────────────────────────────────────────────────────────────────
skin("matcha", "Matcha", "Soft green and cream, calm as a cup of matcha.",
     ["chill", "cute"], 380, 160, [
    frame("Card", 10, 10, 360, 140, shape="rect", radius=28, fillType="linear", angle=160, fill="#fff2f7ea", fill2="#ffdfeccd",
          stroke="#ffbdd5a6", strokeWidth=1.5, fx={"glow": 0.25, "glowColor": "#557fa65a", "shadowY": 3}),
    cover("Album art", 34, 34, 92, 92, shape="rounded", radius=24, placeholder="#ffb6cf98"),
    text("Title", 144, 34, 202, 22, "{title}", font=SERIF, size=17, weight="700", color="#ff3f5a2d"),
    text("Artist", 144, 56, 202, 18, "{artist}", size=12, color="#ff7a9466"),
    progress("Progress", 144, 80, 202, 12, style="wave", thickness=5, color="#ff7fa65a", track="#2a7fa65a", knob=False),
    *controls(144, 96, "#ff5f7f45", play_bg="#ff7fa65a", play_color="#fff2f7ea", small=26, big=30),
    button("Like", 320, 98, 26, "like", style="plain", color="#ff9cc27a", activeColor="#ffef8fab"),
])

# 17 ─ Midnight ─────────────────────────────────────────────────────────────────────────────
skin("midnight", "Midnight", "A quiet navy night: a floating moon, drifting stars and a serif title.",
     ["chill"], 380, 160, [
    frame("Night", 10, 10, 360, 140, shape="rect", radius=24, fillType="linear", angle=150, fill="#ff0c1230", fill2="#ff1d1f4d",
          stroke="#ff2f3870", strokeWidth=1.5, fx={"glow": 0.35, "glowColor": "#882f3870", "shadowY": 4}),
    particles("Stars", 14, 14, 352, 132, kind="sparkle", color="#ffd7deff", direction="up", rate=2, size=7, speed=6, beatBurst=True, burstCount=2),
    sticker("Moon", 324, 20, 30, 30, "builtin:moon", color="#fff8e7b0", fx={"glow": 0.45, "glowColor": "#aaf8e7b0"},
            anim={"type": "float", "speed": 0.4, "amount": 0.6}),
    cover("Album art", 34, 34, 92, 92, shape="circle", borderWidth=2, borderColor="#ff3a447a", placeholder="#ff2f3870"),
    text("Title", 144, 34, 172, 24, "{title}", font=SERIF, size=18, weight="700", color="#fff4efde"),
    text("Artist", 144, 58, 172, 18, "{artist}", font=SERIF, size=13, italic=True, color="#ff9aa3d1"),
    progress("Progress", 144, 80, 156, 10, style="line", thickness=4, color="#fff8e7b0", color2="#ffffd98a", track="#22f8e7b0", knob=False),
    text("Remaining", 306, 77, 40, 16, "{remaining}", font=SERIF, size=10, align="right", color="#889aa3d1", overflow="elide"),
    *controls(144, 96, "#ffc9cff0", play_bg="#fff8e7b0", play_color="#ff10163a", small=26, big=30),
    volume("Volume", 318, 97, 28, color="#ffc9cff0", bg="#26000000", fillColor="#fff8e7b0", track="#33c9cff0", length=100),
])

# 18 ─ Mini Bubble (scales as a whole) ──────────────────────────────────────────────────────
skin("mini-bubble", "Mini Bubble", "A round mini player: album art and a progress ring. Hover it for the controls; drag the edge to scale it.",
     ["minimal", "cute"], 150, 150, [
    frame("Bubble", 8, 8, 134, 134, shape="circle", fillType="cover", fillBlur=0.9, fillDim=0.35, stroke="#40ffffff", strokeWidth=1,
          fx={"glow": 0.4, "glowColor": "#88000000", "shadowY": 4}),
    progress("Ring", 14, 14, 122, 122, style="ring", thickness=4, color="auto:light", track="#26ffffff", knob=False),
    cover("Album art", 34, 34, 82, 82, shape="circle", placeholder="auto:main"),
    frame("Hover veil", 34, 34, 82, 82, shape="circle", fillType="solid", fill="#80000000", strokeType="none", show="hover"),
    button("Previous", 37, 64, 22, "previous", style="plain", color="#ffffffff", show="hover"),
    button("Play / pause", 61, 61, 28, "playpause", style="plain", color="#ffffffff", iconScale=0.75, show="hover"),
    button("Next", 91, 64, 22, "next", style="plain", color="#ffffffff", show="hover"),
], window={"resize": "scale", "minWidth": 100, "maxWidth": 320})

# 19 ─ Neon Sign ────────────────────────────────────────────────────────────────────────────
skin("neon-sign", "Neon Sign", "A glowing neon tube sign that flickers ever so slightly. Controls show up on hover.",
     ["retro", "futuristic"], 380, 158, [
    frame("Wall", 10, 10, 360, 138, shape="rect", radius=22, fillType="solid", fill="#c70a0912", strokeType="none"),
    frame("Tube", 26, 24, 328, 110, shape="rect", radius=18, fillType="none", stroke="#ffff4fd8", strokeWidth=3,
          fx={"glow": 0.75, "glowColor": "#ddff4fd8"}, anim={"type": "breathe", "speed": 0.35, "amount": 0.12}),
    text("Title", 42, 40, 296, 32, "{title}", size=22, weight="300", align="center", color="#fffff2fc", fx={"glow": 0.6, "glowColor": "#ddff4fd8"}),
    text("Artist", 42, 72, 296, 20, "{artist}", size=13, weight="500", align="center", uppercase=True, spacing=3, color="#ff7af7ff",
         fx={"glow": 0.5, "glowColor": "#cc00e5ff"}),
    progress("Progress", 110, 108, 160, 6, style="line", thickness=3, color="#ff7af7ff", color2="#ff7af7ff", track="#227af7ff", knob=False,
             fx={"glow": 0.5, "glowColor": "#cc00e5ff"}, show="nothover"),
    button("Previous", 143, 98, 26, "previous", style="plain", color="#ffffffff", show="hover"),
    button("Play / pause", 175, 96, 30, "playpause", style="circle", color="#ffffffff", bg="#e6ff4fd8", show="hover"),
    button("Next", 211, 98, 26, "next", style="plain", color="#ffffffff", show="hover"),
])

# 20 ─ Ocean ────────────────────────────────────────────────────────────────────────────────
skin("ocean", "Ocean", "Deep blue waves with bubbles rising to the surface.",
     ["chill"], 380, 164, [
    frame("Sea", 10, 10, 360, 144, shape="wave", bump=12, fillType="linear", angle=180, fill="#ff0d4466", fill2="#ff06213a",
          stroke="#ff2f8bb5", strokeWidth=2, fx={"glow": 0.35, "glowColor": "#882f8bb5", "shadowY": 3}),
    viz("Swell", 26, 114, 328, 26, style="wave", bands=36, color="#3360d0ff", color2="#2260a0ff", lineWidth=1.5, fill=True),
    particles("Bubbles", 20, 24, 340, 116, kind="bubbles", color="#aa9fe8ff", direction="up", rate=2, size=9, speed=20, beatBurst=True, burstCount=3),
    cover("Album art", 30, 38, 88, 88, shape="circle", borderWidth=2, borderColor="#ff7fdcff", placeholder="#ff1f6f99"),
    text("Title", 134, 34, 216, 22, "{title}", size=16, weight="700", color="#ffffffff"),
    text("Artist", 134, 56, 216, 18, "{artist}", size=12, color="#ff9fdcf0"),
    progress("Progress", 134, 80, 216, 12, style="wave", thickness=5, color="#ff7fdcff", track="#267fdcff", knob=False),
    *controls(134, 98, "#ffbfeeff", play_bg="#ff1f9fd0", play_color="#ffffffff", small=26, big=32, fx={"glow": 0.3, "glowColor": "#887fdcff"}),
    volume("Volume", 322, 100, 28, color="#ffbfeeff", bg="#33000000", fillColor="#ff7fdcff", track="#337fdcff", length=110),
])

# 21 ─ Pixel Retro ──────────────────────────────────────────────────────────────────────────
P1, P2 = "#ff7cf3c9", "#ffff9ecb"
skin("pixel-retro", "Pixel Retro", "Stair-stepped corners, a monospaced font and LEDs: an old handheld console.",
     ["retro", "cute"], 380, 148, [
    frame("Pixel frame", 10, 10, 360, 128, shape="pixel", bump=6, fillType="solid", fill="#ff17162a", stroke=P1, strokeWidth=4,
          fx={"glow": 0.25, "glowColor": "#887cf3c9"}),
    cover("Album art", 28, 34, 80, 80, shape="rounded", radius=0, borderWidth=3, borderColor=P1, placeholder="#ff3b2f63"),
    sticker("Heart", 122, 33, 16, 16, "builtin:heart", color="#ffff6fae", anim={"type": "heartbeat", "speed": 0.8, "amount": 1.5}),
    text("Title", 144, 30, 208, 22, "{title}", font=MONO, size=15, weight="700", uppercase=True, color=P1),
    text("Artist", 122, 52, 230, 18, "{artist}", font=MONO, size=12, color=P2),
    progress("Progress", 122, 76, 170, 10, style="segments", thickness=8, color=P1, track="#2e7cf3c9"),
    text("Time", 298, 73, 54, 16, "{position}", font=MONO, size=11, align="right", color="#997cf3c9", overflow="elide"),
    button("Previous", 122, 94, 22, "previous", style="plain", color=P1, iconScale=0.9),
    button("Play / pause", 150, 92, 26, "playpause", style="plain", color=P2, iconScale=0.95),
    button("Next", 182, 94, 22, "next", style="plain", color=P1, iconScale=0.9),
    viz("LEDs", 280, 92, 72, 26, style="dots", bands=12, color=P1, color2="#ffff6fae", gap=0.3, roundness=0),
])

# 22 ─ RGB Gamer ────────────────────────────────────────────────────────────────────────────
R1 = "#ff00ff9d"
skin("rgb-gamer", "RGB Gamer", "Chamfered corners and an RGB border that cycles fast, like your keyboard.",
     ["futuristic"], 388, 156, [
    frame("Panel", 10, 10, 368, 136, shape="chamfer", radius=18, fillType="linear", angle=135, fill="#f50a0a10", fill2="#f5141422",
          strokeType="conic", stroke="#ffff2e63", stroke2=R1, stroke3="#ff4d6bff", strokeWidth=2.5, strokeSpin=1.6,
          fx={"glow": 0.5, "glowColor": "#8800ff9d"}),
    cover("Album art", 30, 34, 88, 88, shape="rounded", radius=0, borderWidth=2, borderColor=R1, placeholder="#ff1c2a24"),
    text("Title", 134, 32, 224, 22, "{title}", font=MONO, size=15, weight="700", uppercase=True, color="#ffffffff"),
    text("Artist", 134, 54, 224, 18, "{artist}", font=MONO, size=12, color=R1),
    progress("Progress", 134, 78, 224, 10, style="segments", thickness=8, color=R1, track="#2200ff9d"),
    button("Previous", 134, 96, 26, "previous", style="outline", color="#ffffffff", activeColor=R1),
    button("Play / pause", 166, 94, 30, "playpause", style="outline", color=R1, activeColor=R1, fx={"glow": 0.4, "glowColor": "#cc00ff9d"}),
    button("Next", 202, 96, 26, "next", style="outline", color="#ffffffff", activeColor=R1),
    viz("RGB bars", 240, 94, 80, 30, style="bars", bands=12, rainbow=True, gap=0.3, roundness=0.2),
    volume("Volume", 330, 95, 28, color="#ffffffff", bg="#26ffffff", fillColor=R1, track="#3300ff9d", length=110),
])

# 23 ─ Sakura ───────────────────────────────────────────────────────────────────────────────
skin("sakura", "Sakura", "Soft blossom pink, with petals drifting down.",
     ["cute"], 380, 164, [
    frame("Card", 10, 18, 360, 136, shape="rect", radius=26, fillType="linear", angle=160, fill="#fffff3f7", fill2="#ffffe0eb",
          stroke="#ffffc4d8", strokeWidth=2, fx={"glow": 0.3, "glowColor": "#55ff8fb3", "shadowY": 3}),
    particles("Petals", 14, 20, 352, 130, kind="snow", color="#ffff9cbf", direction="down", rate=2.5, size=8, speed=16, beatBurst=False),
    sticker("Blossom", 324, 2, 46, 46, "builtin:flower", color="#ffff8fb3", anim={"type": "sway", "speed": 0.5, "amount": 0.8}),
    sticker("Little blossom", 300, 24, 22, 22, "builtin:flower", color="#ffffbfd4", rotation=20),
    cover("Album art", 34, 42, 88, 88, shape="rounded", radius=20, borderWidth=3, borderColor="#ffffffff", placeholder="#ffffb3cc"),
    text("Title", 138, 38, 160, 22, "{title}", size=16, weight="700", color="#ff8a3d5c"),
    text("Artist", 138, 60, 208, 18, "{artist}", size=12, color="#ffc27a96"),
    progress("Progress", 138, 84, 208, 12, style="wave", thickness=5, color="#ffff7aa8", track="#33ff7aa8", knob=False),
    *controls(138, 102, "#ffd889a6", play_bg="#ffff8fb3", play_color="#ffffffff", small=26, big=32, fx={"glow": 0.25, "glowColor": "#88ff8fb3"}),
    button("Like", 320, 105, 26, "like", style="plain", color="#ffd889a6", activeColor="#ffff5c93"),
])

# 24 ─ Spooky ───────────────────────────────────────────────────────────────────────────────
skin("spooky", "Spooky", "A friendly little ghost, pumpkin orange and fireflies.",
     ["cute"], 380, 164, [
    frame("Night", 10, 18, 360, 136, shape="rect", radius=24, fillType="linear", angle=160, fill="#ff1d1030", fill2="#ff2d1444",
          stroke="#ffff8a3d", strokeWidth=2, fx={"glow": 0.35, "glowColor": "#99ff8a3d"}),
    particles("Fireflies", 14, 22, 352, 128, kind="stars", color="#88ffcf7a", direction="up", rate=1.2, size=8, speed=10, beatBurst=True, burstCount=2),
    sticker("Ghost", 318, 2, 44, 48, "builtin:ghost", color="#fff2ecff", react={"source": "bass", "scale": 0.12},
            anim={"type": "float", "speed": 0.6, "amount": 1}, click="playpause"),
    cover("Album art", 34, 42, 88, 88, shape="rounded", radius=16, borderWidth=2, borderColor="#ffff8a3d", placeholder="#ff4a2763"),
    text("Title", 138, 38, 172, 22, "{title}", size=16, weight="700", color="#ffffffff"),
    text("Artist", 138, 60, 208, 18, "{artist}", size=12, color="#ffb69bd6"),
    progress("Progress", 138, 84, 208, 12, style="dots", thickness=7, color="#ffff8a3d", track="#33ff8a3d"),
    *controls(138, 102, "#ffffb27a", play_bg="#ffff8a3d", play_color="#ff2d1444", small=26, big=32, fx={"glow": 0.3, "glowColor": "#99ff8a3d"}),
    volume("Volume", 318, 104, 28, color="#ffffb27a", bg="#33000000", fillColor="#ffff8a3d", track="#33ff8a3d", length=100),
])

# 25 ─ Strawberry Milk ──────────────────────────────────────────────────────────────────────
skin("strawberry-milk", "Strawberry Milk", "Creamy pink with a scalloped edge and a bow on top.",
     ["cute"], 380, 168, [
    frame("Milk", 10, 22, 360, 136, shape="scallop", bump=12, fillType="linear", angle=180, fill="#fffff7f9", fill2="#ffffe6ee",
          stroke="#ffffa0b8", strokeWidth=2.5, fx={"glow": 0.25, "glowColor": "#66ff7f9f", "shadowY": 3}),
    sticker("Bow", 166, 2, 48, 34, "builtin:bow", color="#ffff6f91", anim={"type": "wiggle", "speed": 0.35, "amount": 0.5}),
    cover("Album art", 36, 48, 84, 84, shape="rounded", radius=16, borderWidth=3, borderColor="#ffffa0b8", placeholder="#ffffc2d1"),
    text("Title", 136, 46, 210, 22, "{title}", size=16, weight="700", color="#ffb03a5b"),
    text("Artist", 136, 68, 210, 17, "{artist}", size=12, color="#ffd77f98"),
    progress("Progress", 136, 90, 210, 12, style="bar", thickness=5, color="#ffff6f91", color2="#ffffa0b8", track="#26ff6f91", knob=True,
             knobColor="#ffffffff"),
    *controls(136, 106, "#ffe28aa2", play_bg="#ffff6f91", play_color="#ffffffff", small=24, big=28),
    button("Like", 318, 107, 26, "like", style="plain", color="#ffe28aa2", activeColor="#ffff6f91"),
], window={"songChange": "pulse"})

# 26 ─ Terminal (its title-bar lights are the window buttons) ───────────────────────────────
T1 = "#ff5fd35f"
skin("terminal", "Terminal", "A tiny shell window: monospaced, green and blinking. Its traffic lights hide, shrink and open the menu.",
     ["retro", "minimal"], 380, 170, [
    frame("Window", 10, 10, 360, 150, shape="rect", radius=10, fillType="solid", fill="#f50c0f0c", stroke="#ff2b3a2b", strokeWidth=1.5,
          fx={"glow": 0.35, "glowColor": "#88000000", "shadowY": 4}),
    frame("Title bar", 11, 11, 358, 22, shape="rect", radius=9, corners=[9, 9, 0, 0], fillType="solid", fill="#ff161b16", strokeType="none"),
    button("Close", 20, 16, 12, "hide", style="circle", bg="#ffff5f57", color="#aa4d0000", iconScale=0.62, ripple=False),
    button("Minimize", 36, 16, 12, "collapse", style="circle", bg="#fffebc2e", color="#aa5a3a00", iconScale=0.62, ripple=False),
    button("Menu", 52, 16, 12, "menu", style="circle", bg="#ff28c840", color="#aa003a00", iconScale=0.62, ripple=False),
    text("Path", 120, 14, 140, 16, "~/music", font=MONO, size=10, align="center", color="#ff6b7d6b"),
    text("Prompt", 26, 42, 100, 18, "$ now-playing", font=MONO, size=12, color=T1, overflow="elide"),
    text("Cursor", 122, 42, 12, 18, "▋", font=MONO, size=12, color=T1, anim={"type": "blink", "speed": 0.5, "amount": 1}),
    text("Title", 26, 60, 328, 20, "{title}", font=MONO, size=14, weight="700", color="#ffd2ffd2"),
    text("Artist", 26, 80, 328, 18, "by {artist}", font=MONO, size=12, color="#ff7fbf7f"),
    progress("Progress", 26, 104, 240, 10, style="segments", thickness=8, color=T1, track="#1f5fd35f"),
    text("Time", 272, 101, 82, 16, "{position}/{duration}", font=MONO, size=10, align="right", color="#aa5fd35f", overflow="elide"),
    button("Previous", 26, 122, 20, "previous", style="plain", color="#bb5fd35f", iconScale=0.8),
    button("Play / pause", 50, 120, 24, "playpause", style="plain", color=T1, iconScale=0.85),
    button("Next", 78, 122, 20, "next", style="plain", color="#bb5fd35f", iconScale=0.8),
    viz("Meter", 286, 124, 68, 16, style="dots", bands=10, color=T1, color2="#ffd2ffd2", gap=0.3, roundness=0),
], window={"chrome": "never"})

# 27 ─ Tiny Pill (free width) ───────────────────────────────────────────────────────────────
skin("tiny-pill", "Tiny Pill", "Teeny tiny: the controls only show up when the mouse comes by. Drag the edge to widen it.",
     ["minimal"], 308, 76, [
    frame("Pill", 8, 8, 292, 60, shape="rect", radius=9999, fillType="solid", fill="#eb131219", stroke="#26ffffff", strokeWidth=1,
          fx={"glow": 0.3, "glowColor": "#99000000", "shadowY": 3}, pin=STRETCH),
    cover("Album art", 18, 18, 40, 40, shape="circle", spin=True, spinSeconds=8, placeholder="#ff8b5cf6", pin=LEFT_MID),
    text("Title", 68, 18, 132, 18, "{title}", size=13, weight="700", color="#ffffffff", pin=FILL_X),
    text("Artist", 68, 36, 132, 16, "{artist}", size=11, color="#99ffffff", pin=FILL_X),
    progress("Progress", 68, 54, 132, 4, style="line", thickness=4, color="#ffff8fc7", color2="#ffb07cff", track="#1fffffff", knob=False, pin=FILL_X),
    viz("Little bars", 222, 24, 56, 28, style="bars", bands=6, color="#ffff8fc7", color2="#ffb07cff", gap=0.4, roundness=1, show="nothover",
        pin=RIGHT_MID),
    button("Previous", 212, 27, 22, "previous", style="plain", color="#ccffffff", iconScale=0.75, show="hover", pin=RIGHT_MID),
    button("Play / pause", 236, 24, 28, "playpause", style="circle", bg="#ffff8fc7", color="#ff2a0f1f", iconScale=0.6, show="hover", pin=RIGHT_MID),
    button("Next", 266, 27, 22, "next", style="plain", color="#ccffffff", iconScale=0.75, show="hover", pin=RIGHT_MID),
], window={"resize": "free", "minWidth": 240, "maxWidth": 520, "minHeight": 76, "maxHeight": 76})

# =============================================================================================
# Square and portrait players.
# =============================================================================================

# 28 ─ Album Card (portrait, scales) ────────────────────────────────────────────────────────
skin("album-card", "Album Card", "A portrait card: big album art over its own blurred colors, with like and volume. Drag the edge to scale it.",
     ["minimal"], 220, 264, [
    frame("Card", 10, 10, 200, 244, shape="rect", radius=28, fillType="cover", fillBlur=0.9, fillDim=0.5, stroke="auto:light/25",
          strokeWidth=1, fx={"glow": 0.45, "glowColor": "#aa000000", "shadowY": 6}),
    cover("Album art", 52, 26, 116, 116, shape="rounded", radius=18, placeholder="auto:main", fx={"glow": 0.4, "glowColor": "auto:dark/90", "shadowY": 3}),
    text("Title", 26, 150, 168, 22, "{title}", size=16, weight="700", align="center", color="#ffffffff"),
    text("Artist", 26, 172, 168, 17, "{artist}", size=12, align="center", color="auto:light/80"),
    progress("Progress", 26, 194, 168, 10, style="bar", thickness=4, color="auto:light", color2="auto:light", track="auto:light/20", knob=True,
             knobColor="#ffffffff"),
    button("Like", 28, 210, 26, "like", style="plain", color="auto:light/85", activeColor="auto:light"),
    *controls(63, 208, "auto:light", play_bg="#ffffffff", play_color="auto:dark", small=26, big=30),
    volume("Volume", 166, 210, 26, direction="up", color="auto:light/85", bg="#33000000", fillColor="auto:light", track="auto:light/25", length=110),
], window={"resize": "scale", "minWidth": 170, "maxWidth": 400})

# 29 ─ Lava Lamp (portrait) ─────────────────────────────────────────────────────────────────
skin("lava-lamp", "Lava Lamp", "Warm lava blobs drift around the album art, melt into each other and swell with the music.",
     ["chill"], 200, 264, [
    frame("Glass", 10, 10, 180, 244, shape="rect", radius=64, fillType="linear", angle=180, fill="#f21c0a2a", fill2="#f2300b1c",
          strokeType="gradient", stroke="#ffffb02e", stroke2="#ffff3d7f", strokeWidth=2, fx={"glow": 0.45, "glowColor": "#88ff6a3d"}),
    liquid("Lava", 34, 26, 132, 114, color="#ffffb02e", color2="#ffff3d7f", blobs=5, size=0.95, speed=0.7, react=0.55),
    cover("Album art", 72, 55, 56, 56, shape="circle", borderWidth=2, borderColor="#66ffffff", placeholder="#ffff7a3d"),
    text("Title", 26, 148, 148, 22, "{title}", size=15, weight="700", align="center", color="#fffff1e6"),
    text("Artist", 26, 170, 148, 17, "{artist}", size=12, align="center", color="#ffffb59a"),
    progress("Progress", 46, 194, 108, 8, style="glow", thickness=3, color="#ffffb02e", color2="#ffff3d7f", track="#26ffb02e", knob=False),
    *controls(55, 208, "#ffffd2bd", play_bg="#ffff7a3d", play_color="#ff2a0b14", small=24, big=30, fx={"glow": 0.35, "glowColor": "#aaff7a3d"}),
])

# 30 ─ Jelly (square-ish) ───────────────────────────────────────────────────────────────────
skin("jelly", "Jelly", "A wobbly jelly around the album art that changes form on every beat: circle, flower, star.",
     ["cute"], 240, 260, [
    frame("Card", 10, 10, 220, 240, shape="rect", radius=40, fillType="linear", angle=160, fill="#ffeafff6", fill2="#fff3e8ff",
          stroke="#ffd9c9ff", strokeWidth=2, fx={"glow": 0.3, "glowColor": "#55a37cff", "shadowY": 4}),
    frame("Jelly", 66, 24, 108, 108, shape="morph", morphForms="floral", morphTrigger="beat", wobble=0.7, fillType="radial",
          fill="#ffffc4e6", fill2="#ffff86c8", stroke="#ffffffff", strokeWidth=3, fx={"glow": 0.4, "glowColor": "#88ff86c8"}),
    cover("Album art", 87, 45, 66, 66, shape="circle", borderWidth=3, borderColor="#ffffffff", placeholder="#ffc49bff"),
    text("Title", 26, 142, 188, 22, "{title}", size=16, weight="700", align="center", color="#ff5a3f73"),
    text("Artist", 26, 164, 188, 17, "{artist}", size=12, align="center", color="#ff9a83b0"),
    progress("Progress", 60, 189, 120, 8, style="dots", thickness=6, color="#ffff86c8", track="#33a37cff"),
    button("Like", 26, 206, 26, "like", style="plain", color="#ffb59bd6", activeColor="#ffff5ca8"),
    *controls(73, 204, "#ff9a83b0", play_bg="#ffff86c8", play_color="#ffffffff", small=26, big=30),
    volume("Volume", 186, 205, 28, direction="up", color="#ffb59bd6", bg="#1aa37cff", fillColor="#ffff86c8", track="#26a37cff", length=100),
], window={"songChange": "pulse"})

# 31 ─ Polaroid (portrait) ──────────────────────────────────────────────────────────────────
skin("polaroid", "Polaroid", "An instant photo of the album with a handwritten caption. Hover the photo for the controls.",
     ["cute", "retro"], 216, 264, [
    frame("Paper", 10, 12, 196, 244, shape="rect", radius=6, fillType="linear", angle=180, fill="#fffffdf8", fill2="#fff4f0e8",
          stroke="#ffe6e0d4", strokeWidth=1, fx={"glow": 0.35, "glowColor": "#66000000", "shadowY": 5}),
    frame("Tape", 80, 2, 56, 20, shape="rect", radius=2, fillType="solid", fill="#a6f3e3b8", strokeType="none", rotation=-4),
    cover("Photo", 30, 28, 156, 156, shape="rounded", radius=2, placeholder="#ff9fb7c9"),
    frame("Hover veil", 30, 28, 156, 156, shape="rect", radius=2, fillType="solid", fill="#59000000", strokeType="none", show="hover"),
    button("Previous", 46, 91, 30, "previous", style="plain", color="#ffffffff", show="hover"),
    button("Play / pause", 86, 84, 44, "playpause", style="circle", bg="#e6ffffff", color="#ff2f2a40", show="hover"),
    button("Next", 140, 91, 30, "next", style="plain", color="#ffffffff", show="hover"),
    button("Like", 152, 36, 26, "like", style="plain", color="#ffffffff", activeColor="#ffff6f91", show="hover"),
    progress("Progress", 30, 190, 156, 6, style="line", thickness=3, color="#ff4a4458", color2="#ff4a4458", track="#1f4a4458", knob=False),
    text("Title", 26, 199, 164, 22, "{title}", font=FUN, size=16, align="center", color="#ff2f2a40"),
    text("Artist", 26, 220, 164, 18, "{artist}", font=FUN, size=12, align="center", color="#ff7d7690"),
])

# 32 ─ Retro Radio (square-ish) ─────────────────────────────────────────────────────────────
RED, CREAM, BROWN = "#ffd9534a", "#fff6e7c8", "#ff4a1d14"
skin("retro-radio", "Retro Radio", "A 50s tabletop radio: the speaker grille dances, the dial needle tunes through the song.",
     ["retro"], 264, 252, [
    frame("Body", 10, 10, 244, 232, shape="rect", radius=30, fillType="linear", angle=180, fill=RED, fill2="#ffb8392f",
          stroke="#ff8f2a22", strokeWidth=2, fx={"glow": 0.35, "glowColor": "#88000000", "shadowY": 5}),
    frame("Grille", 26, 26, 212, 74, shape="rect", radius=14, fillType="solid", fill="#ff5a1f19", strokeType="none"),
    viz("Speaker", 36, 32, 192, 62, style="dots", bands=16, color=CREAM, color2="#ffffd89a", gap=0.3, roundness=1),
    frame("Dial", 26, 110, 212, 62, shape="rect", radius=12, fillType="linear", angle=180, fill="#fffff4dc", fill2="#fff3dfb8",
          stroke="#ff8f2a22", strokeWidth=2),
    text("Title", 38, 116, 188, 22, "{title}", font=SERIF, size=15, weight="700", color=BROWN),
    text("Artist", 38, 137, 188, 17, "{artist}", font=SERIF, size=11, italic=True, color="#ff8a4a36"),
    progress("Tuning needle", 38, 155, 188, 12, style="line", thickness=2, color=BROWN, color2=BROWN, track="#334a1d14", knob=True,
             knobColor=RED, knobSize=1.2),
    volume("Volume knob", 30, 188, 34, direction="up", color=BROWN, bg=CREAM, fillColor=RED, track="#334a1d14", length=120),
    button("Previous", 76, 191, 28, "previous", style="plain", color=CREAM),
    button("Play / pause", 112, 185, 40, "playpause", style="circle", bg=CREAM, color=RED),
    button("Next", 160, 191, 28, "next", style="plain", color=CREAM),
    button("Like", 200, 188, 34, "like", style="circle", bg=CREAM, color=RED, activeColor=RED),
])

# 33 ─ Square Widget ────────────────────────────────────────────────────────────────────────
skin("square-widget", "Square Widget", "A home-screen style square: the art, the app it plays from, like and volume, over the art's own colors.",
     ["minimal"], 248, 248, [
    frame("Widget", 10, 10, 228, 228, shape="rect", radius=30, fillType="cover", fillBlur=0.85, fillDim=0.5, stroke="auto:light/25",
          strokeWidth=1, fx={"glow": 0.45, "glowColor": "#aa000000", "shadowY": 6}),
    cover("Album art", 26, 26, 92, 92, shape="rounded", radius=18, placeholder="auto:main", fx={"glow": 0.35, "glowColor": "auto:dark/90", "shadowY": 3}),
    text("App", 132, 28, 90, 16, "{player}", size=10, weight="600", uppercase=True, spacing=1, align="right", color="auto:light/70",
         overflow="elide"),
    button("Like", 196, 56, 26, "like", style="plain", color="auto:light/85", activeColor="auto:light"),
    volume("Volume", 194, 90, 28, color="auto:light/85", bg="#33000000", fillColor="auto:light", track="auto:light/25", length=90),
    text("Title", 26, 128, 196, 22, "{title}", size=16, weight="700", color="#ffffffff"),
    text("Artist", 26, 150, 196, 17, "{artist}", size=12, color="auto:light/80"),
    progress("Progress", 26, 173, 196, 10, style="bar", thickness=4, color="auto:light", color2="auto:light", track="auto:light/20", knob=True,
             knobColor="#ffffffff"),
    *controls(77, 188, "auto:light", play_bg="#ffffffff", play_color="auto:dark", small=26, big=30),
], window={"resize": "scale", "minWidth": 180, "maxWidth": 440})

# 34 ─ Kitty Window (square) ────────────────────────────────────────────────────────────────
PINK, WOOD = "#ffff94bd", "#ffd9a47a"
skin("kitty-window", "Kitty Window", "A kitty sits on the windowsill while the album plays outside. The sill fills up as the song goes.",
     ["cute"], 240, 240, [
    frame("Wall", 10, 10, 220, 220, shape="rect", radius=30, fillType="linear", angle=180, fill="#fffff0f6", fill2="#fffde4ee",
          stroke="#ffffc9dc", strokeWidth=2, fx={"glow": 0.3, "glowColor": "#55ff94bd", "shadowY": 4}),
    frame("Curtain rod", 46, 24, 148, 4, shape="rect", radius=9999, fillType="solid", fill="#ffc48a5e", strokeType="none"),
    frame("Left curtain", 52, 26, 22, 92, shape="rect", radius=11, corners=[0, 0, 11, 11], fillType="linear", angle=90,
          fill="#ffffb3cf", fill2=PINK, strokeType="none", anim={"type": "sway", "speed": 0.3, "amount": 0.25}),
    frame("Right curtain", 166, 26, 22, 92, shape="rect", radius=11, corners=[0, 0, 11, 11], fillType="linear", angle=270,
          fill="#ffffb3cf", fill2=PINK, strokeType="none", anim={"type": "sway", "speed": 0.3, "amount": 0.25}),
    frame("Window frame", 74, 30, 92, 92, shape="rect", radius=8, fillType="none", stroke="#fffffaf3", strokeWidth=4),
    cover("View", 78, 34, 84, 84, shape="rounded", radius=5, placeholder="#ffa5d8ff"),
    frame("Mullion", 118, 34, 4, 84, shape="rect", radius=0, fillType="solid", fill="#fffffaf3", strokeType="none"),
    frame("Transom", 78, 74, 84, 4, shape="rect", radius=0, fillType="solid", fill="#fffffaf3", strokeType="none"),
    progress("Sill", 66, 120, 108, 8, style="bar", thickness=8, color=WOOD, color2="#ffc48a5e", track="#ffeed8c2", knob=False),
    sticker("Kitty", 126, 86, 40, 36, "builtin:cat", color="#ff6b6b78", color2="#ffffb3cf", beatSync=True, click="playpause"),
    text("Title", 26, 136, 188, 22, "{title}", size=16, weight="700", align="center", color="#ff6b3b55"),
    text("Artist", 26, 158, 188, 17, "{artist}", size=12, align="center", color="#ffc27a96"),
    button("Like", 33, 184, 26, "like", style="plain", color="#ffe28aa2", activeColor="#ffff5c93"),
    *controls(69, 182, "#ffe28aa2", play_bg=PINK, play_color="#ffffffff", small=26, big=30, gap=10),
    volume("Volume", 181, 184, 26, direction="up", color="#ffe28aa2", bg="#1aff94bd", fillColor=PINK, track="#26ff94bd", length=90),
])

# 35 ─ Pulse (square) ───────────────────────────────────────────────────────────────────────
skin("pulse", "Pulse", "A neon shape that jumps to a new form on every beat around the album art. Made for dancing.",
     ["futuristic"], 252, 252, [
    frame("Stage", 10, 10, 232, 232, shape="rect", radius=44, fillType="linear", angle=160, fill="#f20b0816", fill2="#f21a0c2e",
          strokeType="conic", stroke="#ffff3df0", stroke2="#ff3dd5ff", stroke3="#ff9b5cff", strokeWidth=2, strokeSpin=2.5,
          fx={"glow": 0.45, "glowColor": "#88ff3df0"}),
    frame("Pulse", 68, 24, 116, 116, shape="morph", morphForms="geometric", morphTrigger="beat", wobble=0.8, fillType="radial",
          fill="#ffff3df0", fill2="#ff7c3aed", stroke="#ccffffff", strokeWidth=1.5, fx={"glow": 0.5, "glowColor": "#ccff3df0"}),
    progress("Ring", 88, 44, 76, 76, style="ring", thickness=3, color="#ffffffff", track="#26ffffff", knob=False),
    cover("Album art", 96, 52, 60, 60, shape="circle", placeholder="#ff3dd5ff"),
    text("Title", 26, 148, 200, 22, "{title}", size=16, weight="700", align="center", color="#ffffffff",
         fx={"glow": 0.3, "glowColor": "#99ff3df0"}),
    text("Artist", 26, 170, 200, 17, "{artist}", size=12, align="center", color="#ffd6b8ff"),
    button("Like", 36, 197, 26, "like", style="plain", color="#ffd6b8ff", activeColor="#ffff3df0"),
    *controls(78, 194, "#ffe9dcff", play_bg="#ffff3df0", play_color="#ffffffff", small=26, big=32, fx={"glow": 0.4, "glowColor": "#ccff3df0"}),
    volume("Volume", 188, 196, 28, direction="up", color="#ffe9dcff", bg="#26ffffff", fillColor="#ff3dd5ff", track="#26ffffff", length=110),
])


# =============================================================================================
# Gallery order (the first one is the default player). Templates added by hand to skins/ that are
# not listed here go at the end, in alphabetical order.
ORDER = ["fluffy-cloud", "neon-hud", "living-cover", "album-card", "bass-orb", "jelly", "prism", "frosted-glass",
         "square-widget", "vinyl-deck", "lava-lamp", "cassette", "synthwave", "polaroid", "sakura", "midnight",
         "kitty-window", "strawberry-milk", "rgb-gamer", "pulse", "lofi-cafe", "terminal", "retro-radio", "ocean",
         "aurora", "cyber-glitch", "neon-sign", "bubblegum", "matcha", "spooky", "pixel-retro", "clean-card",
         "tiny-pill", "mini-bubble", "bare-text"]


def sync_cpp(skins_dir, cpp):
    """Keeps src/core/skinmanager.cpp in step with skins/: the gallery order, and the template names,
    descriptions and layer names marked for translation."""
    import re
    found = sorted(f[:-5] for f in os.listdir(skins_dir) if f.endswith(".neco"))
    order = [i for i in ORDER if i in found] + [i for i in found if i not in ORDER]
    metas = {i: json.load(open(os.path.join(skins_dir, i + ".neco"), encoding="utf-8")) for i in order}

    def q(text):
        return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'

    rows = [order[i:i + 4] for i in range(0, len(order), 4)]
    order_cpp = "const QStringList kBuiltinOrder = {\n" + "\n".join(
        "    " + ", ".join(f"QStringLiteral({q(i)})" for i in row) + "," for row in rows) + "\n};"
    strings = "\n".join(f'    QT_TRANSLATE_NOOP("Templates", {q(metas[i]["meta"][k])}),' for i in order for k in ("name", "description"))
    layers = sorted({e["name"] for i in order for e in metas[i]["elements"]})
    layers_cpp = "\n".join(f'    QT_TRANSLATE_NOOP("Layers", {q(n)}),' for n in layers)
    src = open(cpp, encoding="utf-8").read()
    new = re.sub(r"const QStringList kBuiltinOrder = \{.*?\n\};", lambda m: order_cpp, src, count=1, flags=re.S)
    new = re.sub(r"(const char \*const kTemplateStrings\[\] = \{\n).*?(\n\};)", lambda m: m.group(1) + strings + m.group(2), new, count=1, flags=re.S)
    new = re.sub(r"(const char \*const kLayerNames\[\] = \{\n).*?(\n\};)", lambda m: m.group(1) + layers_cpp + m.group(2), new, count=1, flags=re.S)
    if new != src:
        with open(cpp, "w", encoding="utf-8") as f:
            f.write(new)
        print("updated", os.path.normpath(cpp))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    ids = [t[0] for t in T]
    assert len(ids) == len(set(ids)), "duplicate template id"
    for id_, data in T:
        with open(os.path.join(OUT, id_ + ".neco"), "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=1)
            f.write("\n")
    print(f"wrote {len(T)} templates to {os.path.normpath(OUT)}")
    if len(sys.argv) <= 1:  # writing into the repository: keep the C++ lists in step
        sync_cpp(OUT, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "core", "skinmanager.cpp"))
