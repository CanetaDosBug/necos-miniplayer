#!/usr/bin/env python3
"""Generates Neco's Miniplayer's built-in templates (skins/*.neco).

    python3 tools/templates.py && python3 tools/lint_templates.py

Layout rules (checked by lint_templates.py): content keeps >= 16 px from its panel's edge (20+
for bumpy shapes like clouds), panels keep 10 px around them for their glow, text boxes are tall
enough for their font, controls never overlap, and canvases fit the gallery at 1:1 (390 × 264, or
96 × 360 for a slim bar that stands on the edge of the screen).
"""
import json
import os
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "skins")
SANS, MONO, FUN, SERIF = "", "Adwaita Mono", "Fantasque Sans Mono", "Noto Serif"
AERO, LCD, PIXEL, COMIC = "Selawik", "DSEG7 Classic", "VT323", "Comic Neue"
ROUND, SCRIPT, SOFT, GROTESK, TECH, ARCADE = "Fredoka", "Pacifico", "Quicksand", "Manrope", "Orbitron", "Press Start 2P"
ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "template-assets")


def photo(name):
    """A photo from tools/template-assets, as the data: URI a player stores its images in."""
    import base64
    with open(os.path.join(ASSETS, name), "rb") as f:
        return "data:image/jpeg;base64," + base64.b64encode(f.read()).decode()


def svg_uri(svg):
    """A small drawing (an arrow, a petal…) as the data: URI a player stores its images in."""
    import base64
    return "data:image/svg+xml;base64," + base64.b64encode(svg.encode()).decode()


AUTHOR = "Neco's Miniplayer"

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import placeholder_art  # noqa: E402

_BLANKS = {}


def blank(kind, bg, ink, accent=None, base=None):
    """Album-art props for when there is no art: the template's color underneath and one of the
    pictures in placeholder_art.py on top (neco, vinyl, tape, instant, pixel, dusk, scope, disc,
    wax, poster, sparkle), drawn in the
    template's colors. `base` is the color the picture cuts into (default: bg). The picture goes
    into the assets of the template being defined."""
    uri = placeholder_art.data_uri(kind, ink, base or bg, accent)
    name, n = "blank-" + kind, 1
    while _BLANKS.get(name, uri) != uri:
        n += 1
        name = "blank-%s-%d" % (kind, n)
    _BLANKS[name] = uri
    return {"placeholder": bg, "placeholderImage": "asset:" + name}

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
        # A number for "react" is the liquid's own swell prop; the element-level reaction is a dict.
        o = {k: p.pop(k) for k in list(p) if k in META and not (k == "react" and not isinstance(p[k], dict))}
        if t == "text":
            p["text"] = rest[0]
        if t == "sticker":
            p["src"] = rest[0]
        return E(t, name, x, y, w, h, p, o)
    return f


frame, text, cover, progress, viz, sticker, particles, orb, liquid, lyrics = map(make, ["frame", "text", "cover", "progress", "visualizer", "sticker", "particles", "orb", "liquid", "lyrics"])


def button(name, x, y, s, action, **p):
    o = {k: p.pop(k) for k in list(p) if k in META}
    p["action"] = action
    return E("button", name, x, y, s, s, p, o)


def volume(name, x, y, s, w=None, **p):
    """A volume control, `s` tall (and `w` wide when it is an always-there slider or bars)."""
    o = {k: p.pop(k) for k in list(p) if k in META}
    return E("volume", name, x, y, w or s, s, p, o)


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
SCALE_LATER = []  # objects defined further down that scale as a whole (see make_scale)


def skin(id_, name, desc, tags, w, h, els, window=None, assets=None):
    assets = dict(assets or {})
    used = json.dumps(els)
    assets.update({k: v for k, v in _BLANKS.items() if '"asset:%s"' % k in used})
    _BLANKS.clear()
    data = {"format": "necos-miniplayer-skin", "version": 3,
            "meta": {"name": name, "author": AUTHOR, "description": desc, "tags": tags},
            "canvas": {"width": w, "height": h}, "assets": assets, "elements": els}
    if window:
        data["window"] = window
    T.append((id_, data))


# A soft shadow under things that sit right on the wallpaper, to keep them readable.
SHADOW = {"glow": 0.35, "glowColor": "#cc000000", "shadowY": 1}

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
    # The hearts rise inside the cloud and fade before its top: a box low and narrow enough that the
    # longest-lived, most sideways ones still end inside the outline.
    particles("Hearts", 72, 104, 236, 72, kind="hearts", color="#ffff9ec7", direction="up", rate=1, size=10, speed=22, beatBurst=True, burstCount=2),
    cover("Album art", 40, 80, 84, 84, shape="circle", spin=True, spinSeconds=9, hole=True, holeSize=0.14, holeColor="#fffff8fc",
          **blank("vinyl", "#ffffa8cc", "#ff7a3e63", accent="#ffffc4dd"), borderWidth=3, borderColor="#ffffffff", react={"source": "bass", "scale": 0.05}),
    text("Title", 140, 79, 200, 21, "{title}", font=ROUND, size=16, weight="600", color="#ff5b4167"),
    text("Artist", 140, 100, 200, 17, "{artist}", font=ROUND, size=12, color="#ffae7f9c"),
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
    cover("Album art", 30, 34, 88, 88, shape="rounded", radius=0, borderWidth=2, borderColor=C2,
          **blank("scope", "#ff2a1650", "#ff00f0ff", accent="#ffff2bd6"),
          fx={"glow": 0.4, "glowColor": "#ccff2bd6"}),
    # Orbitron in capitals and tracked out was so wide that most titles were cut off mid-letter:
    # in mixed case it keeps its shape and fits twice as much.
    text("Title", 134, 32, 224, 22, "{title}", font=TECH, size=15, weight="700", color=C1,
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
    volume("Volume", 330, 95, 28, style="bubble", direction="up", color=C1, bg="#33000000", fillColor=C1, track="#3300f0ff", length=120),
])

# 3 ─ Living Cover (free resize) ────────────────────────────────────────────────────────────
# The album art fills the left half of the card, edge to edge, and the right half is painted in
# the art's own main color, with the text in the color that reads on it. Every song repaints it.
skin("living-cover", "Living Cover", "The album art fills one half and its main color paints the other, so every song repaints the player. Resize it freely.",
     ["minimal", "chill"], 388, 164, [
    frame("Card", 10, 10, 368, 144, shape="rect", radius=22, fillType="solid", fill="auto:main", strokeType="none",
          fx={"glow": 0.45, "glowColor": "#99000000", "blur": 16, "shadowY": 6}, pin=STRETCH),
    cover("Album art", 10, 10, 184, 144, shape="rounded", corners=[22, 0, 0, 22], transition="fade",
          **blank("dusk", "#ff2b2140", "#ff1b1530", accent="#ffff8fc7"),
          pin={"h": "left", "v": "stretch"}),
    text("Title", 214, 28, 144, 24, "{title}", font=GROTESK, size=18, weight="800", color="auto:text", transition="fade", pin=FILL_X),
    text("Artist", 214, 52, 144, 18, "{artist}", font=GROTESK, size=13, weight="500", color="auto:text/75", transition="fade", pin=FILL_X),
    progress("Progress", 214, 76, 144, 12, style="line", thickness=3, color="auto:text", color2="auto:text", track="auto:text/25", knob=True,
             knobColor="auto:text", knobSize=0.8, pin=FILL_X),
    text("Time", 214, 90, 70, 14, "{position}", font=GROTESK, size=11, weight="600", color="auto:text/70", transition="none", pin=LEFT_MID),
    text("Length", 288, 90, 70, 14, "{duration}", font=GROTESK, size=11, weight="600", align="right", color="auto:text/70", transition="none",
         pin=RIGHT_MID),
    *controls(214, 108, "auto:text", play_bg="auto:text", play_color="auto:main", small=24, big=28, pin=LEFT_MID),
    volume("Volume", 332, 110, 26, style="bubble", direction="up", color="auto:text", bg="#1a000000", fillColor="auto:text", track="auto:text/25",
           length=90, pin=RIGHT_MID),
], window={"resize": "free", "minWidth": 388, "maxWidth": 720, "minHeight": 144, "maxHeight": 220, "songChange": "none"})

# 4 ─ Bass Orb (an object on its own: no card) ─────────────────────────────────────────────
# A ball of molten light, the album art spinning inside it, pulsing with the bass and sending a
# wave out on every beat. The rays around it are the spectrum, the thin ring the song's progress,
# and the song sits under it on the wallpaper. Click the orb to pause; skip from its sides.
ORB_GLOW, ORB_RAY = "#ffff6a2b", "#ffffb347"
skin("bass-orb", "Bass Orb", "A ball of molten light with the album art spinning inside: it pulses with the bass, sends out a wave on every beat and is ringed by the spectrum. Click it to pause.",
     ["futuristic"], 260, 264, [
    viz("Rays", 30, 6, 200, 200, style="radial", bands=40, innerRadius=0.76, color=ORB_RAY, color2="#ffffe08a", gap=0.5, roundness=1, gain=1.1),
    progress("Progress", 58, 34, 144, 144, style="ring", thickness=3, color="#ffffe6c2", track="#30ffffff", knob=False),
    orb("Orb", 70, 46, 120, 120, color="#fffff4dc", color2=ORB_GLOW, pulse=0.12, rippleSize=1.45, rippleColor="#b3ffd9a8", rippleWidth=2,
        showCover=True, spinCover=True, coverSize=0.78, fx={"glow": 0.5, "glowColor": "#b3ff6a2b", "blur": 18}, click="playpause",
        placeholderImage=blank("neco", "#fffff4dc", "#ffa8461c", accent="#ffff6a2b")["placeholderImage"]),
    frame("Hover veil", 78, 54, 104, 104, shape="circle", fillType="solid", fill="#66000000", strokeType="none", show="hover"),
    button("Play / pause", 110, 86, 40, "playpause", style="plain", color="#ffffffff", iconScale=0.7, show="hover"),
    button("Previous", 4, 94, 24, "previous", style="plain", color="#ffffffff", fx=SHADOW, show="hover"),
    button("Next", 232, 94, 24, "next", style="plain", color="#ffffffff", fx=SHADOW, show="hover"),
    text("Title", 14, 212, 232, 24, "{title}", font=TECH, size=16, weight="700", align="center", color="#ffffffff", fx=SHADOW, transition="fade"),
    text("Artist", 14, 236, 232, 18, "{artist}", size=12, weight="500", align="center", color="#ebffffff", fx=SHADOW, transition="fade"),
], window={"songChange": "pulse", "clickEffect": "glow", "clickColor": "#ccffb347"})

# 5 ─ Holo Card (a holographic trading card; id "prism") ─────────────────────────────────────
# The foil turns slowly over the card's edge and its art; the song is the card's name, its length
# the stat in the corner, the artist the type line and the time played the move's power. The art
# window's corners follow the card's.
HOLO = dict(fillType="conic", fill="#ffffc2e0", fill2="#ffb8f5e6", fill3="#ffc9bcff", strokeType="none")
CARD_INK, CARD_SOFT, CARD_PANEL = "#fff4f6ff", "#ffb7bfe6", "#ff1a1f3d"
skin("prism", "Holo Card", "A holographic trading card: the foil turns slowly over its edge and its art, the song is the card's name, its length the stat in the corner and the time played the move's power.",
     ["futuristic", "cute"], 210, 264, [
    frame("Card", 10, 10, 190, 244, shape="rect", radius=14, spin=16, **HOLO, gloss=0.2, glossSize=0.4,
          fx={"glow": 0.4, "glowColor": "#802a1f5c", "blur": 12, "shadowY": 5}),
    frame("Panel", 17, 17, 176, 230, shape="rect", radius=7, fillType="linear", angle=170, fill="#ff222852", fill2=CARD_PANEL, strokeType="none"),
    text("Name", 27, 26, 116, 20, "{title}", font=GROTESK, size=14, weight="800", color=CARD_INK, transition="fade"),
    sticker("Stat note", 143, 30, 12, 13, "builtin:note", color="#ffffc2e0"),
    text("Stat", 155, 26, 29, 20, "{duration}", font=GROTESK, size=12, weight="800", align="right", color="#ffffc2e0", transition="none"),
    frame("Art window", 25, 50, 160, 116, shape="rect", radius=4, spin=16, **HOLO),
    cover("Art", 28, 53, 154, 110, shape="rounded", radius=2, transition="flip",
          **blank("neco", "#ffa9b4f0", "#ff1a1f3d", accent="#ffffffff", base="#ffcbd2fa")),
    frame("Holo art", 28, 53, 154, 110, shape="rect", radius=2, fillType="conic", fill="#33ffc2e0", fill2="#26b8f5e6", fill3="#33c9bcff",
          strokeType="none", spin=16),
    frame("Type line", 25, 170, 160, 20, shape="rect", radius=3, fillType="linear", angle=90, fill="#40c9bcff", fill2="#14ffc2e0",
          strokeType="none"),
    text("Type", 31, 170, 130, 20, "{artist}", font=GROTESK, size=11, weight="600", italic=True, color=CARD_SOFT, transition="fade"),
    sticker("Rarity", 167, 174, 12, 12, "builtin:star", color="#fff2c94c"),
    button("Previous", 27, 200, 24, "previous", style="circle", bg="#26f4f6ff", color=CARD_INK, iconScale=0.5),
    button("Play / pause", 55, 198, 28, "playpause", style="circle", bg="#ffff7ab3", color="#ff1a1f3d", iconScale=0.5, press="pop"),
    button("Next", 87, 200, 24, "next", style="circle", bg="#26f4f6ff", color=CARD_INK, iconScale=0.5),
    text("Power", 116, 196, 68, 32, "{position}", font=GROTESK, size=22, weight="800", align="right", color=CARD_INK, transition="none"),
    progress("Progress", 27, 230, 156, 8, style="line", thickness=2, color="#ffffc2e0", color2="#ffb8f5e6", track="#26f4f6ff", knob=False),
], window={"songChange": "shine", "clickEffect": "sparkles", "clickColor": "#ccffc2e0"})

# 6 ─ Frosted Glass (free resize) ───────────────────────────────────────────────────────────
# One line of frosted glass: the title on the left, the artist and the time played tucked against
# the controls on the right. Nothing listens to the audio, so it costs next to no CPU.
skin("frosted-glass", "Frosted Glass", "One line of real frosted glass on KDE Plasma: the song, the time and the controls. It doesn't listen to the audio, so it barely uses any CPU.",
     ["minimal"], 380, 80, [
    frame("Glass", 10, 10, 360, 60, shape="rect", radius=30, fillType="linear", angle=180, fill="#5c2a2a36", fill2="#5c16161e",
          stroke="#40ffffff", strokeWidth=1, blurBehind=True, fx={"glow": 0.35, "glowColor": "#88000000", "shadowY": 5}, pin=STRETCH),
    text("Title", 32, 30, 124, 20, "{title}", size=14, weight="700", color="#ffffffff", transition="fade", pin=FILL_X),
    text("Artist", 162, 30, 70, 20, "{artist}", size=12, align="right", color="#b8ffffff", transition="fade", pin=RIGHT_MID),
    text("Time", 238, 30, 34, 20, "{position}", size=12, weight="500", align="right", color="#8cffffff", transition="none", pin=RIGHT_MID),
    button("Previous", 278, 29, 22, "previous", style="plain", color="#ccffffff", iconScale=0.8, pin=RIGHT_MID),
    button("Play / pause", 302, 26, 28, "playpause", style="plain", color="#ffffffff", iconScale=0.85, pin=RIGHT_MID),
    button("Next", 332, 29, 22, "next", style="plain", color="#ccffffff", iconScale=0.8, pin=RIGHT_MID),
], window={"resize": "free", "minWidth": 320, "maxWidth": 640, "minHeight": 80, "maxHeight": 80})

# 7 ─ Vinyl Deck ────────────────────────────────────────────────────────────────────────────
skin("vinyl-deck", "Vinyl Deck", "A record player in warm wood: the album art spins as the label at 33 rpm, and the song is engraved on a metal plate.",
     ["retro", "chill"], 388, 168, [
    frame("Plinth", 10, 10, 368, 148, shape="rect", radius=18, fillType="linear", angle=160, fill="#ff3a271b", fill2="#ff1f150e",
          stroke="#ff5a4030", strokeWidth=1.5, fx={"glow": 0.4, "glowColor": "#99000000", "shadowY": 5}),
    frame("Platter", 28, 24, 120, 120, shape="circle", fillType="radial", fill="#ff2c2c31", fill2="#ff0c0c0e", stroke="#ff47474f", strokeWidth=1.5),
    frame("Grooves", 38, 34, 100, 100, shape="circle", fillType="none", stroke="#1effffff", strokeWidth=1),
    frame("Grooves 2", 48, 44, 80, 80, shape="circle", fillType="none", stroke="#16ffffff", strokeWidth=1),
    cover("Record label", 62, 58, 52, 52, shape="circle", spin=True, spinSeconds=1.8, hole=True, holeSize=0.14, holeColor="#ff141414",
          **blank("vinyl", "#ffd9a46b", "#ff3a2414", accent="#ffd9a46b", base="#ff141414")),
    frame("Tonearm", 140, 30, 5, 84, shape="rect", radius=9999, fillType="linear", angle=90, fill="#ffd8d8de", fill2="#ff8d8d96",
          strokeType="none", rotation=22),
    frame("Pivot", 146, 24, 16, 16, shape="circle", fillType="radial", fill="#ffeeeeef", fill2="#ff7a7a84", strokeType="none"),
    # The song is engraved on a brushed metal plate set into the wood.
    frame("Plate", 172, 22, 190, 60, shape="rect", radius=4, fillType="linear", angle=170, fill="#ffe2ded6", fill2="#ffa8a398",
          strokeType="none", bevel=0.7, bevelStyle="sunken", bevelSize=3),
    *[frame("Plate screw", x, y, 5, 5, shape="circle", fillType="radial", fill="#fff4f2ee", fill2="#ff6d685f", strokeType="none")
      for x in (177, 352) for y in (27, 72)],
    text("Title", 188, 28, 158, 26, "{title}", font=SERIF, size=17, weight="700", color="#ff2e241b", outline="sunken",
         outlineColor="#b3ffffff", transition="fade"),
    text("Artist", 188, 54, 158, 18, "{artist}", font=SERIF, size=12, italic=True, color="#ff5c4d3e", transition="fade"),
    progress("Progress", 174, 88, 188, 10, style="bar", thickness=4, color="#ffd9a46b", color2="#fff0c48a", track="#26f6e8d6", knob=True,
             knobColor="#fff6e8d6"),
    button("Like", 174, 108, 26, "like", style="plain", color="#ffcfae8c", activeColor="#ffff8f8f"),
    *controls(220, 105, "#ffe6cfb3", play_bg="#ffd9a46b", play_color="#ff2a1b11", small=26, big=32),
    volume("Volume", 332, 106, 30, style="knob", color="#ffe6cfb3", bg="#ff4a3828", fillColor="#ffd9a46b", track="#33f6e8d6", length=100),
])

# 8 ─ Cassette ──────────────────────────────────────────────────────────────────────────────
# A mixtape: the song is handwritten in pen on the label's ruled lines, side A and the time played
# on its mustard band. Through the window the reels turn, and the tape really travels: it unwinds
# off the left reel and builds up on the right one as the song plays. The controls sit in the
# opening along the bottom edge, between the capstan holes.
TAPE_BROWN, TAPE_WINDOW, PEN = "#ff6e4b35", "#ff17131a", "#ff22307a"
REEL_L, REEL_R, REEL_Y = 136, 244, 115   # reel centers
TEETH = dict(shape="star", sides=6, inner=0.45, fillType="solid", fill="#ff2b2830", strokeType="none", anim={"type": "spin", "speed": 0.45})
skin("cassette", "Cassette", "A mixtape with a handwritten label: the reels turn and the tape travels from the left reel to the right one as the song plays.",
     ["retro", "cute"], 380, 244, [
    frame("Cassette", 10, 10, 360, 224, shape="rect", radius=14, fillType="linear", angle=180, fill="#ff34313b", fill2="#ff222027",
          stroke="#ff46424f", strokeWidth=1.5, fx={"glow": 0.35, "glowColor": "#88000000", "blur": 14, "shadowY": 5}),
    *[frame("Screw", x, y, 8, 8, shape="circle", fillType="radial", fill="#ff8d8a96", fill2="#ff3a3742", strokeType="none")
      for x, y in ((16, 16), (356, 16), (16, 220), (356, 220))],
    frame("Label", 28, 22, 324, 132, shape="rect", radius=6, fillType="solid", fill="#fff5eedc", strokeType="none"),
    frame("Lines", 28, 22, 324, 132, shape="custom", path="M14 30 H310 M14 54 H310", viewBox="0 0 324 132", fillType="none",
          stroke="#4d22307a", strokeWidth=1),
    frame("Band", 28, 84, 324, 62, shape="rect", radius=0, fillType="solid", fill="#ffe9a83f", strokeType="none"),
    text("Title", 44, 30, 292, 24, "{title}", font=COMIC, size=18, weight="700", color=PEN, transition="typewriter"),
    text("Artist", 44, 55, 292, 20, "{artist}", font=COMIC, size=14, weight="700", color="#cc22307a", transition="typewriter"),
    text("Side", 46, 96, 32, 36, "A", font=COMIC, size=28, weight="700", color="#ff3a2a10", transition="none"),
    text("Time", 286, 104, 52, 22, "{position}", font=COMIC, size=16, weight="700", align="right", color="#ff3a2a10", transition="none"),
    frame("Tape window", 104, 88, 172, 54, shape="rect", radius=27, fillType="solid", fill=TAPE_WINDOW, stroke="#ff0c0a0e", strokeWidth=2),
    # The tape on each reel: the left pack is eaten away as the song plays, the right one grows.
    progress("Tape left", REEL_L - 22, REEL_Y - 22, 44, 44, style="ring", thickness=13, color=TAPE_WINDOW, track=TAPE_BROWN, knob=False,
             interactive=False),
    progress("Tape right", REEL_R - 22, REEL_Y - 22, 44, 44, style="ring", thickness=13, color=TAPE_BROWN, track="#00000000", knob=False,
             interactive=False),
    frame("Left hub", REEL_L - 9, REEL_Y - 9, 18, 18, shape="circle", fillType="solid", fill="#fff3eef8", strokeType="none"),
    frame("Left teeth", REEL_L - 6, REEL_Y - 6, 12, 12, **TEETH),
    frame("Right hub", REEL_R - 9, REEL_Y - 9, 18, 18, shape="circle", fillType="solid", fill="#fff3eef8", strokeType="none"),
    frame("Right teeth", REEL_R - 6, REEL_Y - 6, 12, 12, **TEETH),
    frame("Opening", 70, 172, 240, 62, shape="custom", path="M0 0 H240 L222 62 H18 Z", viewBox="0 0 240 62", fillType="linear", angle=180,
          fill="#ff2a2830", fill2="#ff1c1a20", stroke="#ff46424f", strokeWidth=1),
    *[frame("Capstan hole", x, 194, 14, 14, shape="circle", fillType="solid", fill="#ff0c0b0e", strokeType="none") for x in (102, 264)],
    *controls(156, 188, "#ffd9d4e6", play_bg="#ffe9a83f", play_color="#ff2a2024", small=24, big=30, gap=8),
], window={"songChange": "none", "clickEffect": "ring", "clickColor": "#99e9a83f"})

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
# The sky low down, where the sun is sliced (as it comes out on screen, the horizon's glow included):
# the slices are painted in it, so they read as the sky showing through.
SKY_LOW = ("#ff57185a", "#ff8e256d")
SW_SKY = ("#ff170a2e", "#ff4a1259", "#ffa8295f")


def sun_slices(size, cuts):
    """Bars across a disc of `size`, each as wide as the disc at its rows (in the disc's own rows,
    starting at the first cut)."""
    r, top = size / 2, cuts[0][0]

    def half(y):
        return max(0.0, r * r - (y - r) ** 2) ** 0.5

    d = []
    for a, b in cuts:
        w = max(half(a), half(b)) + 1
        d.append("M%.2f %g H%.2f V%g H%.2f Z" % (r - w, a - top, r + w, b - top, r - w))
    return " ".join(d)


SUN = (26, 30, 112)   # the sun (the album art): left, top, size
SUN_CUTS = [(62, 65), (72, 76), (83, 88), (95, 101)]   # slices, in the sun's own rows
SUN_SVG = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1">'
           '<stop offset="0" stop-color="#ffe066"/><stop offset="1" stop-color="#ff4f8b"/></linearGradient></defs>'
           '<rect width="100" height="100" fill="url(#s)"/></svg>')
# The album art is the sun: round, sliced like the 80s sun with the sky showing through, warmed
# toward its bottom and setting behind the glowing grid.
_cut_top, _cut_bottom = SUN[1] + SUN_CUTS[0][0], SUN[1] + SUN_CUTS[-1][1]
skin("synthwave", "Synthwave", "An 80s sunset: the album art is the sliced sun, setting behind a glowing grid under a magenta sky.",
     ["retro", "futuristic"], 388, 176, [
    frame("Sky", 10, 10, 368, 156, shape="rect", radius=20, fillType="linear", angle=180, fill=SW_SKY[0], fill2=SW_SKY[1],
          fill3=SW_SKY[2], stroke="#55ff4fd8", strokeWidth=1.5, fx={"glow": 0.4, "glowColor": "#99ff4fd8"}),
    cover("Album art", SUN[0], SUN[1], SUN[2], SUN[2], shape="circle", transition="fade", placeholder="#ffff9a5c", placeholderImage="asset:sun",
          fx={"glow": 0.5, "glowColor": "#aaff7a59", "blur": 16}, react={"source": "bass", "scale": 0.03}),
    frame("Sun warmth", SUN[0], SUN[1], SUN[2], SUN[2], shape="circle", fillType="linear", angle=180, fill="#00ffe066", fill2="#8cff4f8b",
          strokeType="none", react={"source": "bass", "scale": 0.03}),
    frame("Sun slices", SUN[0], _cut_top, SUN[2], _cut_bottom - _cut_top, shape="custom", path=sun_slices(SUN[2], SUN_CUTS),
          viewBox="0 0 %g %g" % (SUN[2], _cut_bottom - _cut_top), fillType="linear", angle=180, fill=SKY_LOW[0], fill2=SKY_LOW[1],
          strokeType="none"),
    frame("Ground", 10, 132, 368, 34, shape="rect", radius=20, corners=[0, 0, 20, 20], fillType="linear", angle=180,
          fill="#ff2a0a3d", fill2="#ff12041f", strokeType="none"),
    frame("Grid", 10, 133, 368, 33, shape="custom", path=synth_grid(368, 33, 20), viewBox="0 0 368 33", fillType="none",
          stroke="#66ff4fd8", strokeWidth=1),
    frame("Horizon", 10, 131, 368, 2, shape="rect", radius=0, fillType="solid", fill="#ffff4fd8", strokeType="none",
          fx={"glow": 0.6, "glowColor": "#ffff4fd8"}, react={"source": "bass", "glow": 0.4}),
    text("Title", 160, 28, 202, 27, "{title}", font=SCRIPT, size=17, color="#fffff0fa",
         fx={"glow": 0.35, "glowColor": "#ccff4fd8"}),
    text("Artist", 160, 54, 202, 16, "{artist}", font=TECH, size=11, weight="600", color="#ff5ff2ff"),
    progress("Progress", 160, 77, 202, 8, style="glow", thickness=3, color="#ff5ff2ff", color2="#ffff4fd8", track="#2a5ff2ff", knob=False),
    *controls(160, 91, "#ffffd6f5", play_bg="#ffff4fd8", play_color="#ffffffff", small=24, big=28, fx={"glow": 0.4, "glowColor": "#ccff4fd8"}),
    button("Like", 338, 93, 24, "like", style="plain", color="#ffffd6f5", activeColor="#ffff4fd8"),
], window={"songChange": "colorwave", "songChangeColor": "#ffff4fd8", "songChangeStrength": 0.5}, assets={"sun": svg_uri(SUN_SVG)})

# 10 ─ Aurora (a strip of northern night: the lights are the visualizer) ─────────────────────
# Green curtains dance over the hills to the music; the lit window of the cabin plays and pauses.
AUR_GREEN, AUR_HILL, AUR_TEXT = "#ff6bf2b0", "#ff04110f", "#ffd4f3e8"


def star_dots(w, h, n, seed=7):
    """A sprinkle of tiny stars (little squares, so they stay crisp)."""
    import random
    rnd = random.Random(seed)
    d = []
    for _ in range(n):
        x, y, s = rnd.uniform(2, w - 3), rnd.uniform(2, h - 3), rnd.choice((1.1, 1.1, 1.5, 2))
        d.append("M%.1f %.1f h%g v%g h-%g Z" % (x, y, s, s, s))
    return " ".join(d)


def hills(w, h, r):
    """Low hills along the bottom of the strip, the bottom corners rounded like the panel's."""
    pts = [(0, 0.2), (0.3, 0.1), (0.56, 0.36), (0.76, 0.12), (0.9, 0.04), (1, 0.2)]
    d = "M0 %g" % (pts[0][1] * h)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        mx = (x0 + x1) / 2 * w
        d += " C%g %g %g %g %g %g" % (mx, y0 * h, mx, y1 * h, x1 * w, y1 * h)
    return d + " V%g A%g %g 0 0 1 %g %g H%g A%g %g 0 0 1 0 %g Z" % (h - r, r, r, w - r, h, r, r, r, h - r)


def cabin():
    """A little log cabin: walls, a pitched roof with eaves and a chimney (viewBox 0 0 60 40)."""
    return "M8 40 V20 L4 21 L30 4 L44 13 V5 H50 V17 L56 21 L52 20 V40 Z"


skin("aurora", "Aurora", "Northern lights dance over the hills to the music. The lit window of the little cabin plays and pauses.",
     ["chill"], 388, 168, [
    frame("Night", 10, 10, 368, 148, shape="rect", radius=20, fillType="linear", angle=180, fill="#ff04121a", fill2="#ff0e2a33",
          stroke="#1fffffff", strokeWidth=1, fx={"glow": 0.4, "glowColor": "#99000000", "blur": 16, "shadowY": 6}),
    frame("Stars", 22, 18, 344, 84, shape="custom", path=star_dots(344, 84, 34), viewBox="0 0 344 84", fillType="solid",
          fill="#b3e8f6ff", strokeType="none"),
    viz("Aurora", 26, 20, 336, 88, style="bars", bands=96, color="#666bf2b0", color2="#006bf2b0", gap=0.12, roundness=1, gain=1.2,
        symmetric=True, fx={"glow": 0.6, "glowColor": "#b36bf2b0", "blur": 16}),
    viz("Aurora veil", 60, 34, 268, 74, style="bars", bands=56, color="#2e9b8cff", color2="#009b8cff", gap=0.2, roundness=1, gain=0.8,
        fx={"glow": 0.4, "glowColor": "#808f7cff", "blur": 12}),
    frame("Hills", 10, 92, 368, 66, shape="custom", path=hills(368, 66, 20), viewBox="0 0 368 66", fillType="solid", fill=AUR_HILL,
          strokeType="none"),
    frame("Cabin", 296, 70, 60, 40, shape="custom", path=cabin(), viewBox="0 0 60 40", fillType="solid", fill=AUR_HILL, strokeType="none"),
    button("Play / pause", 315, 87, 22, "playpause", style="rounded", radius=0.1, bg="#ffffc76b", color="#ff3a2306", iconScale=0.6,
           hover="none", fx={"glow": 0.6, "glowColor": "#ccffb547", "blur": 10}),
    text("Title", 26, 104, 196, 19, "{title}", font=SOFT, size=14, weight="700", color=AUR_TEXT, transition="fade"),
    text("Artist", 26, 123, 196, 16, "{artist}", font=SOFT, size=11, weight="500", color="#a6b5e6d8", transition="fade"),
    progress("Progress", 232, 130, 56, 8, style="line", thickness=2, color=AUR_GREEN, color2=AUR_GREEN, track="#265e8a80", knob=False),
    button("Previous", 236, 104, 22, "previous", style="plain", color="#ccd4f3e8", iconScale=0.6),
    button("Next", 262, 104, 22, "next", style="plain", color="#ccd4f3e8", iconScale=0.6),
], window={"songChange": "colorwave", "songChangeColor": AUR_GREEN, "songChangeStrength": 0.5, "clickEffect": "glow", "clickColor": "#ccffc76b"})

# 11 ─ Bare Text (free width) ───────────────────────────────────────────────────────────────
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

# 12 ─ Bubblegum (a gumball machine) ───────────────────────────────────────────────────────
# The album art is the prize gumball in the middle of the glass; the others jiggle with the
# music. The coin knob plays and pauses, and the song is written on the price sticker.
GUM_RED = "#ffe63b2e"
GUM_COLORS = ["#ffe63b2e", "#ffffc93a", "#ff3b8ee6", "#ff4cc36a", "#fff7efe2", "#ffff8a3d", "#ffff6fae"]


def gumballs(cx, cy, r, d=19, top=0.42, hidden=None):
    """Gumballs packed in a round globe (center cx, cy, radius r) up to `top` × r above its middle,
    each a little glossy ball that jiggles with a different part of the music. Balls that would sit
    entirely under `hidden` = (x, y, radius) (the prize gumball) are left out."""
    import random
    rnd = random.Random(12)
    out, k, row = [], 0, 0
    sources = ["bass", "beat", "mid", "bass", "treble"]
    y = cy + r - d / 2 - 3
    while y > cy - r * top:
        x = cx - r + (d / 2 if row % 2 == 0 else d)
        while x < cx + r:
            inside = (x - cx) ** 2 + (y - cy) ** 2 <= (r - d / 2 - 2.5) ** 2
            under = hidden and (x - hidden[0]) ** 2 + (y - hidden[1]) ** 2 < (hidden[2] - d / 2) ** 2
            if inside and not under:
                c = rnd.choice(GUM_COLORS)
                out.append(frame("Gumball", x - d / 2 + rnd.uniform(-1, 1), y - d / 2, d, d, shape="circle", fillType="radial", fill=c,
                                 fill2=c, strokeType="none", gloss=0.55, glossSize=0.42, bevel=0.35, bevelStyle="sunken", bevelSize=3,
                                 react={"source": sources[k % len(sources)], "bounce": 1 + k % 3}))
                k += 1
            x += d + 0.5
        y -= d * 0.87
        row += 1
    return out


def dome(w, h):
    return "M0 %g C0 %g %g 0 %g 0 C%g 0 %g %g %g %g Z" % (h, h * 0.2, w * 0.2, w / 2, w * 0.8, w, h * 0.2, w, h)


def machine_base(w, h, inset):
    return "M%g 0 H%g L%g %g Q%g %g %g %g H%g Q0 %g 0 %g Z" % (inset, w - inset, w, h - 8, w, h, w - 8, h, 8, h, h - 8)


skin("bubblegum", "Gumball Machine", "A gumball machine: the album art is the prize gumball, the others jiggle with the music, and the coin knob plays and pauses.",
     ["cute", "retro"], 230, 264, [
    frame("Base", 46, 168, 138, 88, shape="custom", path=machine_base(138, 88, 10), viewBox="0 0 138 88", fillType="linear", angle=90,
          fill="#ffc72a1f", fill2="#ffef4f3f", fill3="#ffc72a1f", strokeType="none", gloss=0.25, glossSize=0.3,
          fx={"glow": 0.35, "glowColor": "#66000000", "blur": 10, "shadowY": 4}),
    frame("Glass", 43, 22, 144, 144, shape="circle", fillType="radial", fill="#1affffff", fill2="#33dff3ff", stroke="#b3ffffff", strokeWidth=2,
          fx={"glow": 0.3, "glowColor": "#40000000", "blur": 10, "shadowY": 3}),
    *gumballs(115, 94, 72, top=0.5, hidden=(115, 98, 31)),
    cover("Prize gumball", 84, 67, 62, 62, shape="circle", gloss=0.5, borderWidth=2, borderColor="#e6ffffff", transition="zoom",
          **blank("neco", "#ffff9ec8", "#ff8a1d3a", accent="#ffffffff", base="#ffffc4dd"), react={"source": "bass", "scale": 0.04}),
    frame("Shine", 62, 36, 50, 34, shape="circle", fillType="linear", angle=160, fill="#73ffffff", fill2="#00ffffff", strokeType="none", rotation=-28),
    frame("Lid", 88, 10, 54, 18, shape="custom", path=dome(54, 18), viewBox="0 0 54 18", fillType="linear", angle=90, fill="#ffc72a1f",
          fill2="#ffef4f3f", fill3="#ffc72a1f", strokeType="none", gloss=0.4, glossSize=0.5),
    frame("Collar", 68, 162, 94, 12, shape="rect", radius=5, fillType="linear", angle=180, fill="#fff2f4f6", fill2="#ff9aa2ab", strokeType="none"),
    button("Previous", 62, 186, 24, "previous", style="plain", color="#e6fff1e8", iconScale=0.6),
    button("Play / pause", 95, 180, 40, "playpause", style="glossy", bg="#ffdfe4ea", color="#ffa3261b", iconScale=0.42, press="spin"),
    button("Next", 144, 186, 24, "next", style="plain", color="#e6fff1e8", iconScale=0.6),
    frame("Price sticker", 62, 224, 106, 26, shape="rect", radius=4, fillType="solid", fill="#fffff8ec", strokeType="none", rotation=-2,
          fx={"glow": 0.2, "glowColor": "#4d000000", "blur": 3, "shadowY": 1}),
    text("Title", 68, 224, 94, 16, "{title}", font=ROUND, size=12, weight="600", align="center", color="#ff6b1a14", rotation=-2),
    text("Artist", 68, 238, 94, 12, "{artist}", font=ROUND, size=9, weight="500", align="center", color="#ffa0665e", rotation=-2),
], window={"songChange": "pulse", "clickEffect": "ring", "clickColor": "#ccffffff"})

# 13 ─ Receipt (a thermal till receipt for the song; id "clean-card") ────────────────────────
# Torn top and bottom, the shop is the music app, the song is the line item, the progress is a
# dotted line and the visualizer prints as a barcode. A pink stamp says it's paid (or on hold).
RECEIPT_INK, RECEIPT_GREY, STAMP_PINK = "#ff262422", "#ff7d7973", "#ffe0457b"


def torn_paper(w, h, tooth=10, depth=5):
    """A strip of paper torn along a zigzag at the top and at the bottom."""
    n = int(w // tooth)
    step = w / n
    top = " ".join("L%.2f %g L%.2f %g" % (i * step + step / 2, 0, (i + 1) * step, depth) for i in range(n))
    bottom = " ".join("L%.2f %g L%.2f %g" % (w - i * step - step / 2, h, w - (i + 1) * step, h - depth) for i in range(n))
    return "M0 %g %s L%g %g %s Z" % (depth, top, w, h - depth, bottom)


RULE = "M0 1 H148"
skin("clean-card", "Receipt", "A till receipt for the song that's playing: the shop is your music app, the barcode prints to the beat and a pink stamp says it's paid.",
     ["minimal", "cute"], 210, 264, [
    frame("Paper", 15, 8, 180, 248, shape="custom", path=torn_paper(180, 248), viewBox="0 0 180 248", fillType="linear", angle=180,
          fill="#fffdfdfa", fill2="#fff4f3ee", strokeType="none", fx={"glow": 0.3, "glowColor": "#59000000", "blur": 10, "shadowY": 4}),
    text("Shop", 31, 24, 148, 18, "{player}", font=MONO, size=13, weight="700", align="center", color=RECEIPT_INK, overflow="elide",
         transition="none"),
    text("Date", 31, 42, 148, 15, "{date}  {time}", font=MONO, size=10, align="center", color=RECEIPT_GREY, transition="none"),
    frame("Rule", 31, 61, 148, 2, shape="custom", path=RULE, viewBox="0 0 148 2", fillType="none", stroke=RECEIPT_GREY, strokeWidth=1,
          dash="dashed", dashLength=3, dashGap=2),
    text("Item", 31, 68, 104, 16, "1× {title}", font=MONO, size=11, weight="700", color=RECEIPT_INK, transition="typewriter"),
    text("Price", 137, 68, 42, 16, "{duration}", font=MONO, size=11, weight="700", align="right", color=RECEIPT_INK, transition="none"),
    text("Artist", 47, 84, 132, 15, "{artist}", font=MONO, size=10, color=RECEIPT_GREY, transition="typewriter"),
    frame("Rule 2", 31, 104, 148, 2, shape="custom", path=RULE, viewBox="0 0 148 2", fillType="none", stroke=RECEIPT_GREY, strokeWidth=1,
          dash="dashed", dashLength=3, dashGap=2),
    text("Played label", 31, 110, 80, 16, "Played", font=MONO, size=11, color=RECEIPT_INK, transition="none"),
    text("Played", 111, 110, 68, 16, "{position}", font=MONO, size=11, weight="700", align="right", color=RECEIPT_INK, transition="none"),
    progress("Progress", 31, 128, 148, 8, style="dots", thickness=3, color=RECEIPT_INK, track="#33262422"),
    viz("Barcode", 37, 144, 136, 30, style="bars", bands=44, color=RECEIPT_INK, color2=RECEIPT_INK, gap=0.4, roundness=0, gain=1.1,
        addBars=False),
    button("Previous", 50, 182, 26, "previous", style="plain", color=RECEIPT_INK, iconScale=0.6),
    button("Play / pause", 82, 180, 30, "playpause", style="outline", color=RECEIPT_INK, iconScale=0.5),
    button("Next", 118, 182, 26, "next", style="plain", color=RECEIPT_INK, iconScale=0.6),
    text("Thanks", 31, 218, 80, 16, "Thank you!", font=MONO, size=11, color=RECEIPT_GREY, transition="none"),
    button("Like", 155, 183, 24, "like", style="plain", color=RECEIPT_GREY, activeColor=STAMP_PINK, iconScale=0.65, press="bounce"),
    frame("Stamp", 110, 210, 64, 28, shape="rect", radius=4, fillType="none", stroke=STAMP_PINK, strokeWidth=2, rotation=-14, opacity=0.85),
    text("Paid", 110, 212, 64, 24, "PAID", font=MONO, size=16, weight="700", align="center", spacing=2, color=STAMP_PINK, rotation=-14,
         opacity=0.85, show="playing", transition="none"),
    text("On hold", 110, 212, 64, 24, "HOLD", font=MONO, size=16, weight="700", align="center", spacing=2, color=STAMP_PINK, rotation=-14,
         opacity=0.85, show="paused", transition="none"),
], window={"songChange": "none", "clickEffect": "none"})

# 14 ─ VCR Screen (the on-screen display of a video recorder; id "cyber-glitch") ──────────────
# The blue screen a tape deck shows: PLAY or PAUSE in the corner, the tape speed, the song in
# big blocky letters, a band of tracking noise that jitters with the music and the time code.
VCR_BLUE, VCR_WHITE = "#ff0018a8", "#fff4f6ff"
OSD = {"glow": 0.5, "glowColor": "#cc000a40", "blur": 2, "shadowX": 1, "shadowY": 1}
scanlines = " ".join("M0 %g H364" % y for y in range(1, 176, 3))

skin("cyber-glitch", "VCR Screen", "The blue screen of a video recorder: PLAY in the corner, the song in big blocky letters, tracking noise that jitters with the music and a running time code.",
     ["retro"], 388, 200, [
    frame("Screen", 10, 10, 368, 180, shape="rect", radius=18, fillType="radial", fill="#ff0a24c0", fill2="#ff00128a", stroke="#ff0b0c14",
          strokeWidth=3, fx={"glow": 0.4, "glowColor": "#99000000", "blur": 14, "shadowY": 5}),
    frame("Scanlines", 12, 12, 364, 176, shape="custom", path=scanlines, viewBox="0 0 364 176", fillType="none", stroke="#1a000000",
          strokeWidth=1),
    frame("Play mark", 30, 31, 16, 20, shape="custom", path="M0 0 L16 10 L0 20 Z", viewBox="0 0 16 20", fillType="solid", fill=VCR_WHITE,
          strokeType="none", fx=OSD, show="playing"),
    frame("Pause mark", 30, 31, 16, 20, shape="custom", path="M0 0 H6 V20 H0 Z M10 0 H16 V20 H10 Z", viewBox="0 0 16 20", fillType="solid",
          fill=VCR_WHITE, strokeType="none", fx=OSD, show="paused"),
    text("Play", 54, 26, 120, 30, "PLAY", font=PIXEL, size=24, color=VCR_WHITE, fx=OSD, show="playing", transition="none", click="playpause"),
    text("Pause", 54, 26, 120, 30, "PAUSE", font=PIXEL, size=24, color=VCR_WHITE, fx=OSD, show="paused", transition="none", click="playpause"),
    text("Speed", 262, 26, 96, 30, "SP", font=PIXEL, size=24, align="right", color=VCR_WHITE, fx=OSD, transition="none"),
    text("Title", 30, 62, 328, 33, "{title}", font=PIXEL, size=26, uppercase=True, color=VCR_WHITE, fx=OSD, transition="typewriter"),
    text("Artist", 30, 95, 328, 23, "{artist}", font=PIXEL, size=18, uppercase=True, color="#ffb9c6ff", fx=OSD, transition="typewriter"),
    viz("Tracking noise", 14, 122, 360, 18, style="scope", color="#8cf4f6ff", color2="#40f4f6ff", lineWidth=1, gain=1.6),
    button("Previous", 30, 146, 28, "previous", icon="seekback", style="plain", color=VCR_WHITE, iconScale=0.7, fx=OSD),
    button("Play / pause", 62, 146, 28, "playpause", style="plain", color=VCR_WHITE, iconScale=0.7, fx=OSD),
    button("Next", 94, 146, 28, "next", icon="seekfwd", style="plain", color=VCR_WHITE, iconScale=0.7, fx=OSD),
    progress("Progress", 136, 153, 134, 14, style="segments", thickness=10, color=VCR_WHITE, track="#40f4f6ff"),
    text("Time", 278, 144, 80, 30, "{position}", font=PIXEL, size=24, align="right", color=VCR_WHITE, fx=OSD, transition="none"),
], window={"songChange": "glitch", "songChangeStrength": 0.7, "clickEffect": "none"})

# 15 ─ Lofi Café ────────────────────────────────────────────────────────────────────────────
skin("lofi-cafe", "Lofi Café", "A paper ticket in coffee tones: a coffee ring on it fills in as the song plays, and a café cat keeps you company.",
     ["chill", "cute"], 388, 168, [
    frame("Ticket", 10, 12, 368, 144, shape="ticket", radius=16, bump=10, fillType="linear", angle=180, fill="#fff7ecdc", fill2="#ffeedcc4",
          stroke="#ffcfb08a", strokeWidth=1.5, fx={"glow": 0.3, "glowColor": "#55000000", "shadowY": 4}),
    frame("Perforation", 132, 26, 4, 116, shape="custom", path="M2 0 V100", viewBox="0 0 4 100", fillType="none", stroke="#ffcfb08a",
          strokeWidth=1.5, dash="dashed"),
    cover("Album art", 34, 40, 88, 88, shape="rounded", radius=14, **blank("dusk", "#ffe8cfa8", "#ff5b3a24", accent="#fff7ecdc")),
    text("Title", 148, 35, 206, 24, "{title}", font=SERIF, size=17, weight="700", color="#ff5b3a24"),
    text("Artist", 148, 59, 206, 18, "{artist}", font=SERIF, size=13, italic=True, color="#ff9a7556"),
    # A coffee cup was set down on the ticket: its ring is the song's progress, darkening round
    # as the song plays, with the play button where the cup stood.
    frame("Old ring", 183, 86, 50, 50, shape="circle", fillType="none", stroke="#1f8a5a36", strokeWidth=1.5),
    progress("Coffee ring", 180, 84, 48, 48, style="ring", thickness=3.5, color="#b38a5a36", track="#298a5a36", knob=False),
    button("Previous", 148, 95, 26, "previous", style="plain", color="#ff8a5a36"),
    button("Play / pause", 188, 92, 32, "playpause", style="rounded", bg="#ff8a5a36", color="#fff7ecdc"),
    button("Next", 234, 95, 26, "next", style="plain", color="#ff8a5a36"),
    sticker("Café cat", 298, 92, 56, 52, "builtin:cat", color="#ffc9a27e", color2="#fff2b8a0", speed=0.6, beatSync=True, click="playpause"),
])

# 16 ─ Tea Tin (a tin of matcha with a paper label wrapped round it; id "matcha") ──────────────
# Matcha-green metal with a washi label: the song is written down it in two columns, title on the
# right like a tea's name, the album art is the round seal beside a leaf, the lid's seam fills in
# gold as the song plays and the controls are printed on the label's green foot band.
MATCHA, MATCHA_DEEP, MATCHA_INK, WASHI = "#ff8db360", "#ff5e8238", "#ff2f4a1e", "#fff6f0de"
TIN = dict(fillType="linear", angle=90, fill="#ff668c3f", fill2="#ffa9cc80", fill3="#ff5a7f36", strokeType="none")
LEAF = "M2 22 C3 10 13 2 30 2 C29 15 19 23 2 22 Z"
skin("matcha", "Tea Tin", "A tin of matcha with a washi label wrapped round it: the song written down it in two columns, the album art as its round seal, and the lid's seam fills in gold as the song plays.",
     ["chill", "cute"], 240, 264, [
    frame("Shadow", 30, 238, 180, 18, shape="circle", fillType="radial", fill="#59243318", fill2="#00243318", strokeType="none"),
    frame("Bottom rim", 44, 230, 152, 18, shape="circle", **dict(TIN, fill="#ff557a31", fill2="#ff95ba6a", fill3="#ff4c6f2b")),
    frame("Tin", 44, 52, 152, 188, shape="rect", radius=0, **TIN),
    frame("Lid", 40, 22, 160, 36, shape="rect", radius=6, corners=[4, 4, 3, 3], **dict(TIN, fill="#ff6f9648", fill2="#ffb4d68a", fill3="#ff628a3c"),
          fx={"glow": 0.3, "glowColor": "#4d1c2a10", "blur": 4, "shadowY": 2}),
    frame("Lid top", 40, 14, 160, 17, shape="circle", fillType="linear", angle=180, fill="#ffc6e0a2", fill2="#ff86ab5a", strokeType="none"),
    frame("Seam", 44, 58, 152, 5, shape="rect", radius=0, fillType="linear", angle=180, fill="#6624380f", fill2="#0024380f", strokeType="none"),
    progress("Progress", 44, 54, 152, 8, style="line", thickness=3, color="#fff3dc8c", color2="#fff3dc8c", track="#00000000", knob=False),
    frame("Label", 44, 76, 152, 150, shape="rect", radius=0, fillType="linear", angle=90, fill="#ffe2d8bc", fill2=WASHI, fill3="#ffd9cdae",
          strokeType="none"),
    frame("Printed rule", 52, 84, 136, 108, shape="rect", radius=2, fillType="none", stroke="#995e8238", strokeWidth=1),
    cover("Seal", 64, 100, 52, 52, shape="circle", borderWidth=2, borderColor=MATCHA, transition="fade",
          **blank("neco", "#ffdcebc6", MATCHA_INK, accent=MATCHA_DEEP, base="#ffeaf3dc")),
    frame("Leaf", 74, 160, 32, 24, shape="custom", path=LEAF, viewBox="0 0 32 24", fillType="solid", fill=MATCHA, strokeType="none", rotation=-8),
    frame("Leaf vein", 74, 160, 32, 24, shape="custom", path="M4 21 C12 14 19 9 27 5", viewBox="0 0 32 24", fillType="none",
          stroke="#ccf6f0de", strokeWidth=1.2, rotation=-8),
    text("Title", 120, 125, 102, 26, "{title}", font=SERIF, size=17, weight="700", color=MATCHA_INK, rotation=90, transition="fade"),
    text("Artist", 100, 129, 102, 18, "{artist}", font=SOFT, size=11, weight="600", color="#ff6b7f4f", rotation=90, transition="fade"),
    frame("Foot band", 44, 198, 152, 28, shape="rect", radius=0, **dict(TIN, fill="#ff5d8137", fill2=MATCHA, fill3="#ff557a31")),
    button("Previous", 62, 201, 22, "previous", style="plain", color=WASHI, iconScale=0.6),
    button("Play / pause", 96, 199, 26, "playpause", style="outline", color=WASHI, iconScale=0.5),
    button("Next", 134, 201, 22, "next", style="plain", color=WASHI, iconScale=0.6),
    button("Like", 162, 201, 22, "like", style="plain", color="#ccf6f0de", activeColor="#fffff2c4", iconScale=0.6, press="bounce"),
], window={"songChange": "none", "clickEffect": "ring", "clickColor": "#99f6f0de"})

# 17 ─ Night Building (an apartment block late at night; id "midnight") ─────────────────────
# Each column of windows lights up floor by floor with its part of the music, the album art hangs
# in the big top-floor window, the song is on the plaque over the door, the door plays and pauses
# and the curb lights up along the street as the song goes.
NB_SKY, NB_WALL, NB_LIGHT, NB_BRASS = "#ff0b1230", "#ff2a2335", "#ffffc65c", "#ffd9b26a"


def crescent(s=24):
    """A thin moon: a disc with a bite taken out of its right side."""
    r = s / 2
    return "M%g 0 A%g %g 0 1 0 %g %g A%g %g 0 0 1 %g 0 Z" % (r, r, r, r, s, r * 1.25, r * 1.25, r)


skin("midnight", "Night Building", "An apartment block late at night: its windows light up floor by floor with the music, the album art hangs in the top-floor window, the song is on the door plaque and the door plays and pauses.",
     ["chill"], 240, 264, [
    frame("Sky", 10, 10, 220, 244, shape="rect", radius=18, fillType="linear", angle=180, fill=NB_SKY, fill2="#ff1e2752", strokeType="none",
          fx={"glow": 0.4, "glowColor": "#99000000", "blur": 14, "shadowY": 5}),
    frame("Stars", 20, 18, 200, 70, shape="custom", path=star_dots(200, 70, 16, seed=4), viewBox="0 0 200 70", fillType="solid",
          fill="#b3e8ecff", strokeType="none"),
    frame("Moon", 28, 26, 22, 22, shape="custom", path=crescent(22), viewBox="0 0 22 22", fillType="solid", fill="#fff4ead0", strokeType="none",
          fx={"glow": 0.5, "glowColor": "#80f4ead0", "blur": 10}),
    frame("Water tank", 152, 14, 22, 22, shape="custom", path="M2 0 H20 V13 H2 Z M4 13 L3 22 M18 13 L19 22 M11 13 V22", viewBox="0 0 22 22",
          fillType="solid", fill="#ff1d1826", stroke="#ff1d1826", strokeWidth=1.5),
    frame("Building", 52, 34, 136, 206, shape="rect", radius=0, fillType="linear", angle=90, fill="#ff241e2e", fill2=NB_WALL, fill3="#ff1f1a28",
          strokeType="none"),
    frame("Parapet", 48, 30, 144, 6, shape="rect", radius=1, fillType="solid", fill="#ff3a3147", strokeType="none"),
    frame("Ledges", 52, 98, 136, 76, shape="custom", path="M0 1 H136 M0 26 H136 M0 48.5 H136 M0 71 H136", viewBox="0 0 136 76",
          fillType="none", stroke="#ff3a3147", strokeWidth=2),
    frame("Top window", 92, 42, 56, 52, shape="rect", radius=2, fillType="solid", fill="#ff3d2f22", stroke=NB_LIGHT, strokeWidth=2,
          fx={"glow": 0.45, "glowColor": "#99ffb547", "blur": 12}),
    cover("Album art", 96, 46, 48, 44, shape="rounded", radius=0, transition="fade",
          **blank("neco", "#ffffd894", "#ff3d2a17", accent="#ff8a5a2b", base="#ffffe7b8")),
    viz("Windows", 64, 102, 112, 68, style="dots", bands=5, color=NB_LIGHT, color2="#ffffe3a6", gap=0.42, roundness=0, gain=1.05,
        addBars=False, fx={"glow": 0.3, "glowColor": "#66ffb547", "blur": 6}),
    frame("Plaque", 70, 176, 100, 32, shape="rect", radius=3, fillType="linear", angle=180, fill="#ff3b2c1c", fill2="#ff2a1f14", stroke=NB_BRASS,
          strokeWidth=1.5),
    text("Title", 76, 177, 88, 17, "{title}", font=SERIF, size=12, weight="700", align="center", color="#fff6e6c2", transition="fade"),
    text("Artist", 76, 193, 88, 14, "{artist}", font=SERIF, size=9, italic=True, align="center", color="#ffc9ab7a", transition="fade"),
    frame("Door", 103, 209, 34, 31, shape="rect", radius=2, corners=[14, 14, 0, 0], fillType="linear", angle=180, fill="#ff5a3c25",
          fill2="#ff3e2918", stroke="#ff1a120c", strokeWidth=1),
    button("Play / pause", 107, 210, 26, "playpause", style="circle", bg="#ffffd58a", color="#ff3e2918", iconScale=0.5, hover="glow",
           fx={"glow": 0.45, "glowColor": "#99ffb547", "blur": 8}),
    button("Previous", 70, 212, 22, "previous", style="plain", color="#ffe8d2a4", iconScale=0.6),
    button("Next", 148, 212, 22, "next", style="plain", color="#ffe8d2a4", iconScale=0.6),
    frame("Street", 10, 240, 220, 14, shape="rect", radius=18, corners=[0, 0, 18, 18], fillType="solid", fill="#ff23222f", strokeType="none"),
    progress("Curb", 28, 236, 184, 8, style="line", thickness=3, color=NB_LIGHT, color2=NB_LIGHT, track="#26ffc65c", knob=False),
], window={"songChange": "none", "clickEffect": "glow", "clickColor": "#99ffc65c"})

# 18 ─ Mini Bubble (scales as a whole) ──────────────────────────────────────────────────────
skin("mini-bubble", "Mini Bubble", "A round mini player: album art and a progress ring. Hover it for the controls; drag the edge to scale it.",
     ["minimal", "cute"], 150, 150, [
    frame("Bubble", 8, 8, 134, 134, shape="circle", fillType="cover", fillBlur=0.9, fillDim=0.35, stroke="#40ffffff", strokeWidth=1,
          fx={"glow": 0.4, "glowColor": "#88000000", "shadowY": 4}),
    progress("Ring", 14, 14, 122, 122, style="ring", thickness=4, color="auto:light", track="#26ffffff", knob=False),
    cover("Album art", 34, 34, 82, 82, shape="circle", **blank("neco", "#ffffd0e6", "#ff7a2350", accent="#ffff8fc7")),
    frame("Hover veil", 34, 34, 82, 82, shape="circle", fillType="solid", fill="#80000000", strokeType="none", show="hover"),
    button("Previous", 37, 64, 22, "previous", style="plain", color="#ffffffff", show="hover"),
    button("Play / pause", 61, 61, 28, "playpause", style="plain", color="#ffffffff", iconScale=0.75, show="hover"),
    button("Next", 91, 64, 22, "next", style="plain", color="#ffffffff", show="hover"),
], window={"resize": "scale", "minWidth": 100, "maxWidth": 320})

# 19 ─ Neon Sign ────────────────────────────────────────────────────────────────────────────
skin("neon-sign", "Neon Sign", "A glowing neon tube sign that stutters on like a real tube when the song changes. Controls show up on hover.",
     ["retro", "futuristic"], 380, 158, [
    frame("Wall", 10, 10, 360, 138, shape="rect", radius=22, fillType="solid", fill="#c70a0912", strokeType="none"),
    frame("Tube", 26, 24, 328, 110, shape="rect", radius=18, fillType="none", stroke="#ffff4fd8", strokeWidth=3,
          fx={"glow": 0.75, "glowColor": "#ddff4fd8"}, anim={"type": "breathe", "speed": 0.35, "amount": 0.12}),
    text("Title", 42, 34, 296, 38, "{title}", font=SCRIPT, size=21, align="center", color="#fffff2fc", fx={"glow": 0.6, "glowColor": "#ddff4fd8"}),
    text("Artist", 42, 72, 296, 20, "{artist}", size=13, weight="500", align="center", uppercase=True, spacing=3, color="#ff7af7ff",
         fx={"glow": 0.5, "glowColor": "#cc00e5ff"}),
    progress("Progress", 110, 108, 160, 6, style="line", thickness=3, color="#ff7af7ff", color2="#ff7af7ff", track="#227af7ff", knob=False,
             fx={"glow": 0.5, "glowColor": "#cc00e5ff"}, show="nothover"),
    button("Previous", 143, 98, 26, "previous", style="plain", color="#ffffffff", show="hover"),
    button("Play / pause", 175, 96, 30, "playpause", style="circle", color="#ffffffff", bg="#e6ff4fd8", show="hover"),
    button("Next", 211, 98, 26, "next", style="plain", color="#ffffffff", show="hover"),
], window={"songChange": "flicker", "songChangeStrength": 0.8})

# 20 ─ Porthole (a brass porthole in a ship's cabin; id "ocean") ────────────────────────────
# The sea at dusk through a riveted brass porthole, bubbles rising past the glass and the waterline
# filling in as the song plays. The album art is in the middle of the life ring hanging beside it,
# three brass push buttons sit under the ring and the song is engraved on the brass plate.
BRASS = dict(fillType="linear", angle=135, fill="#fff6dc94", fill2="#ffc0913f", fill3="#ff7d5622")
BRASS_INK, BUOY_RED, BUOY_WHITE = "#ff4a3410", "#ffd8432f", "#fff6f1e6"


def ring_rivets(cx, cy, r, n=12, s=7):
    """Brass rivet heads spaced evenly round a circle."""
    import math
    return [frame("Rivet", cx + r * math.cos(2 * math.pi * k / n) - s / 2, cy + r * math.sin(2 * math.pi * k / n) - s / 2, s, s,
                  shape="circle", fillType="radial", fill="#fffff0c0", fill2="#ff8a6326", strokeType="none") for k in range(n)]


def arcs(r, c, spans, w):
    """Arcs of a circle (radius r around c, c) between the given angles, in degrees."""
    import math
    d = []
    for a0, a1 in spans:
        p0 = (c + r * math.cos(math.radians(a0)), c + r * math.sin(math.radians(a0)))
        p1 = (c + r * math.cos(math.radians(a1)), c + r * math.sin(math.radians(a1)))
        d.append("M%.2f %.2f A%g %g 0 0 1 %.2f %.2f" % (p0[0], p0[1], r, r, p1[0], p1[1]))
    return " ".join(d)


PH = (110, 104, 80)     # the porthole's center and outer radius
BUOY = (250, 84, 42)    # the life ring's
skin("ocean", "Porthole", "The sea at dusk through a riveted brass porthole: bubbles rise past the glass, the waterline fills in as the song plays, and the album art hangs beside it in a life ring.",
     ["chill"], 320, 264, [
    frame("Hull", 10, 10, 300, 244, shape="rect", radius=16, fillType="linear", angle=160, fill="#ff2a5466", fill2="#ff1a3644", strokeType="none",
          fx={"glow": 0.4, "glowColor": "#99000000", "blur": 14, "shadowY": 5}),
    frame("Seams", 10, 10, 300, 244, shape="custom", path="M0 60 H300 M0 186 H300 M200 0 V60 M120 186 V244", viewBox="0 0 300 244",
          fillType="none", stroke="#1f000000", strokeWidth=1.5),
    frame("Porthole", PH[0] - PH[2], PH[1] - PH[2], PH[2] * 2, PH[2] * 2, shape="circle", strokeType="none", bevel=0.8, bevelSize=8, **BRASS,
          fx={"glow": 0.4, "glowColor": "#99000000", "blur": 10, "shadowY": 4}),
    frame("Inner ring", PH[0] - 64, PH[1] - 64, 128, 128, shape="circle", fillType="linear", angle=315, fill="#fff2d48a", fill2="#ff9a7030",
          strokeType="none", bevel=0.7, bevelStyle="sunken", bevelSize=5),
    frame("Sea", PH[0] - 57, PH[1] - 57, 114, 114, shape="circle", fillType="image", fillImage="asset:sea", fillBlur=0, fillDim=0.05,
          stroke="#ff3a2a10", strokeWidth=2),
    particles("Bubbles", PH[0] - 34, PH[1] - 40, 68, 88, kind="bubbles", color="#b3d8f4ff", direction="up", rate=2, size=7, speed=16,
              beatBurst=True, burstCount=3),
    progress("Waterline", PH[0] - 48, PH[1] + 8, 96, 14, style="wave", thickness=4, color="#ffe8f7ff", track="#59e8f7ff", knob=False),
    frame("Glare", PH[0] - 46, PH[1] - 50, 60, 40, shape="circle", fillType="linear", angle=160, fill="#40ffffff", fill2="#00ffffff",
          strokeType="none", rotation=-30),
    *ring_rivets(PH[0], PH[1], 72),
    frame("Peg", BUOY[0] - 5, 22, 10, 10, shape="circle", **dict(BRASS, strokeType="none")),
    frame("Rope", BUOY[0] - 1, 30, 2, 14, shape="rect", radius=1, fillType="solid", fill="#ffd9c49a", strokeType="none"),
    frame("Life ring", BUOY[0] - BUOY[2], BUOY[1] - BUOY[2], BUOY[2] * 2, BUOY[2] * 2, shape="circle", fillType="none", stroke=BUOY_WHITE,
          strokeWidth=16, fx={"glow": 0.35, "glowColor": "#80000000", "blur": 8, "shadowY": 3}),
    frame("Red bands", BUOY[0] - BUOY[2], BUOY[1] - BUOY[2], BUOY[2] * 2, BUOY[2] * 2, shape="custom",
          path=arcs(34, 42, [(-70, -20), (20, 70), (110, 160), (200, 250)], 16), viewBox="0 0 84 84", fillType="none", stroke=BUOY_RED,
          strokeWidth=16),
    cover("Album art", BUOY[0] - 26, BUOY[1] - 26, 52, 52, shape="circle", transition="spin",
          **blank("neco", "#ff9cc6dc", "#ff16354a", accent="#ffffffff", base="#ffc4dfec")),
    button("Previous", 207, 141, 24, "previous", style="glossy", bg="#ffc9a04a", color=BRASS_INK, iconScale=0.46),
    button("Play / pause", 235, 138, 30, "playpause", style="glossy", bg="#ffd9b25a", color=BRASS_INK, iconScale=0.46, press="pop"),
    button("Next", 269, 141, 24, "next", style="glossy", bg="#ffc9a04a", color=BRASS_INK, iconScale=0.46),
    frame("Name plate", 34, 198, 252, 40, shape="rect", radius=4, strokeType="none", bevel=0.6, bevelSize=3, **BRASS,
          fx={"glow": 0.3, "glowColor": "#80000000", "blur": 6, "shadowY": 2}),
    *[frame("Screw", x, 214, 8, 8, shape="circle", fillType="radial", fill="#ffe8c77a", fill2="#ff7d5622", strokeType="none") for x in (40, 272)],
    text("Title", 50, 200, 220, 20, "{title}", font=SERIF, size=14, weight="700", align="center", color=BRASS_INK, outline="sunken",
         outlineColor="#99fff3cf", transition="fade"),
    text("Artist", 50, 219, 220, 16, "{artist}", font=SERIF, size=11, italic=True, align="center", color="#ff6e5020", transition="fade"),
], window={"songChange": "wave", "songChangeStrength": 0.5, "clickEffect": "ring", "clickColor": "#99f6dc94"}, assets={"sea": photo("ocean-dusk.jpg")})

# 21 ─ Pixel Retro (an RPG dialogue box) ───────────────────────────────────────────────────
# The song speaks in an old role-playing game's text box: the album art is the speaker's portrait,
# the artist their name, the title is typed out letter by letter, a row of hearts fills up as the
# song plays, and the blinking ▼ moves on to the next song.
RPG_BOX, RPG_EDGE, RPG_GOLD, RPG_RED = "#ff141428", "#fff2e8cf", "#ffffc857", "#ffff4d5e"
HEART_PIX = [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]


def heart_stencil(n, px=2, gap=4, pad=1):
    """A box with n pixel hearts cut out of it (even-odd): laid over a bar, the bar only shows
    through the hearts."""
    w = n * 7 * px + (n - 1) * gap
    d = ["M0 0 H%g V%g H0 Z" % (w + 2 * pad, 6 * px + 2 * pad)]
    for k in range(n):
        x0 = pad + k * (7 * px + gap)
        for y, row in enumerate(HEART_PIX):
            x = 0
            while x < 7:
                if row[x] == "#":
                    e = x
                    while e < 7 and row[e] == "#":
                        e += 1
                    d.append("M%g %g H%g V%g H%g Z" % (x0 + x * px, pad + y * px, x0 + e * px, pad + (y + 1) * px, x0 + x * px))
                    x = e
                else:
                    x += 1
    return " ".join(d), w


HEARTS_D, HEARTS_W = heart_stencil(10)
skin("pixel-retro", "Pixel Retro", "An old role-playing game's text box: the album art is the portrait, the title types itself out, hearts fill up as the song plays and the blinking arrow skips ahead.",
     ["retro", "cute"], 380, 170, [
    frame("Text box", 10, 10, 360, 150, shape="pixel", bump=6, fillType="solid", fill=RPG_BOX, stroke=RPG_EDGE, strokeWidth=4,
          fx={"glow": 0.3, "glowColor": "#99000000", "blur": 10, "shadowY": 4}),
    frame("Inner edge", 18, 18, 344, 134, shape="pixel", bump=4, fillType="none", stroke="#4df2e8cf", strokeWidth=2),
    cover("Portrait", 30, 38, 84, 84, shape="rounded", radius=0, borderWidth=3, borderColor=RPG_EDGE, transition="none",
          **blank("pixel", "#ff2a2a52", RPG_EDGE)),
    text("Name", 130, 28, 222, 23, "{artist}", font=PIXEL, size=18, color=RPG_GOLD, transition="none"),
    text("Title", 130, 52, 222, 22, "{title}", font=ARCADE, size=11, color=RPG_EDGE, transition="typewriter", transitionTime=1400),
    progress("Hearts", 130, 84, HEARTS_W + 2, 14, style="bar", thickness=14, color=RPG_RED, color2=RPG_RED, track="#ff47243a", knob=False,
             pin=LEFT_MID),
    frame("Heart cutouts", 129, 83, HEARTS_W + 4, 16, shape="custom", path=HEARTS_D, viewBox="0 0 %g 14" % (HEARTS_W + 2),
          fillType="solid", fill=RPG_BOX, fillRule="evenodd", strokeType="none", pin=LEFT_MID),
    text("Time", 312, 81, 40, 20, "{position}", font=PIXEL, size=16, align="right", color="#b3f2e8cf", transition="none", overflow="elide"),
    button("Previous", 130, 110, 22, "previous", style="plain", color=RPG_EDGE, iconScale=0.85),
    button("Play / pause", 158, 108, 26, "playpause", style="plain", color=RPG_GOLD, iconScale=0.9),
    button("Next", 190, 110, 22, "next", style="plain", color=RPG_EDGE, iconScale=0.85),
    text("More", 330, 120, 22, 20, "▼", font=MONO, size=14, align="center", color=RPG_EDGE, transition="none", click="next",
         anim={"type": "blink", "speed": 0.7, "amount": 1}),
], window={"songChange": "none", "clickEffect": "none"})

# 22 ─ Keycaps (a corner of a mechanical keyboard; id "rgb-gamer") ───────────────────────────
# The controls are keycaps, each lit from underneath in its own color, swelling with the music. The
# spacebar plays and pauses and carries the title, a little screen shows the artist and the time,
# the knob is the volume and the light bar along the front fills in as the song goes.
KEY_DARK = (dict(fillType="linear", angle=180, fill="#ff30333c", fill2="#ff15161b", strokeType="none"),
            dict(fillType="linear", angle=180, fill="#ff40444f", fill2="#ff32353f", strokeType="none"))
KEY_LIGHT = (dict(fillType="linear", angle=180, fill="#ffe4e2ec", fill2="#ffa9a6b8", strokeType="none"),
             dict(fillType="linear", angle=180, fill="#fffdfdff", fill2="#ffe9e7f1", strokeType="none"))
KEY_LEGEND = "#ffe9edf7"


RGB = ["#ffff3d7f", "#ffff8a3d", "#ffffd93d", "#ff3dff8a", "#ff3dd5ff", "#ff6a6bff", "#ffc23dff"]
BANDS = ["bass", "mid", "treble", "level", "mid", "bass", "treble"]


def keycap(name, x, y, w, h=40, light=False, k=0):
    """A sculpted keycap seen from above: the skirt and, a little higher up, the dished top. The
    light under it (one color of the rainbow per key) swells with its own part of the music."""
    skirt, top = KEY_LIGHT if light else KEY_DARK
    return [frame(name + " key", x, y, w, h, shape="rect", radius=7, **skirt,
                  fx={"glow": 0.3, "glowColor": RGB[k % len(RGB)], "blur": 9}, react={"source": BANDS[k % len(BANDS)], "glow": 0.8}),
            frame(name + " top", x + 4, y + 2, w - 8, h - 9, shape="rect", radius=5, **top)]


KEYS = [("Previous", "previous"), ("Next", "next"), ("Back 10 seconds", "seekback"), ("Forward 10 seconds", "seekfwd"), ("Shuffle", "shuffle"),
        ("Repeat", "repeat")]
skin("rgb-gamer", "Keycaps", "A corner of a mechanical keyboard: the controls are keycaps with the RGB backlight dancing under them, the spacebar plays and carries the title and the knob is the volume.",
     ["futuristic"], 388, 194, [
    frame("Case", 10, 10, 368, 174, shape="rect", radius=14, fillType="linear", angle=180, fill="#ff24262d", fill2="#ff111216", stroke="#ff3a3d46",
          strokeWidth=1, fx={"glow": 0.45, "glowColor": "#99000000", "blur": 14, "shadowY": 6}),
    frame("Screen", 26, 26, 336, 26, shape="rect", radius=4, fillType="solid", fill="#ff050608", stroke="#1fffffff", strokeWidth=1),
    text("Artist", 34, 27, 240, 23, "{artist}", font=PIXEL, size=18, color="#ffdbe6ff", transition="typewriter"),
    text("Time", 286, 27, 68, 23, "{position}", font=PIXEL, size=18, align="right", color="#ffdbe6ff", transition="none"),
    *[part for i, (name, action) in enumerate(KEYS) for part in keycap(name, 26 + i * 46, 60, 42, k=i)],
    *[button(name, 29 + i * 46, 60, 36, action, style="plain", color=KEY_LEGEND, activeColor="#ff46e8ff", iconScale=0.46, press="squish",
             hover="none", ripple=False) for i, (name, action) in enumerate(KEYS)],
    volume("Volume", 314, 63, 34, style="knob", color="#ffd7dbe4", bg="#ff2b2e36", fillColor="#ff46e8ff", track="#33ffffff"),
    *keycap("Spacebar", 26, 106, 272, light=True, k=4),
    button("Play / pause", 36, 106, 36, "playpause", style="plain", color="#ff2a2838", iconScale=0.5, press="squish", hover="none", ripple=False),
    text("Title", 76, 108, 212, 27, "{title}", font=GROTESK, size=15, weight="800", color="#ff2a2838", transition="slideleft", click="playpause"),
    *keycap("Like", 310, 106, 42, k=0),
    button("Like", 313, 106, 36, "like", style="plain", color=KEY_LEGEND, activeColor="#ffff3d7f", iconScale=0.46, press="bounce", hover="none",
           ripple=False),
    progress("Light bar", 26, 156, 336, 8, style="glow", thickness=3, color="#ffff3d7f", color2="#ff3dd5ff", track="#1fffffff", knob=False),
], window={"songChange": "colorwave", "songChangeStrength": 0.5, "clickEffect": "none"})

# 23 ─ Fortune Strip (a paper fortune tied to a cherry branch; id "sakura") ────────────────────
# Cherry blossoms against the spring sky, petals drifting down, and a long paper fortune hanging
# from the branch above: the song is written down it, the album art is its red seal, a red line
# fills in down the paper as the song plays and the controls are printed at its foot.
PETAL = ('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 20 20"><path d="M10 19 C3 14 3 6 7.5 1.5 '
         'L10 4 L12.5 1.5 C17 6 17 14 10 19 Z" fill="#ffc3d4"/><path d="M10 18 C7 13 7.5 8 10 5" fill="none" stroke="#f59ab5" '
         'stroke-width="0.8"/></svg>')
SUMI, SEAL_RED, PAPER = "#ff3a2a2e", "#ffc8352b", "#fffbf6ea"
skin("sakura", "Fortune Strip", "A paper fortune tied to a cherry branch: petals drift down, the song is written down the paper, the album art is its red seal and a red line fills in as the song plays.",
     ["cute", "chill"], 360, 236, [
    frame("Blossoms", 10, 10, 340, 216, shape="rect", radius=18, fillType="image", fillImage="asset:sakura", fillBlur=0, fillDim=0,
          stroke="#99ffffff", strokeWidth=1, fx={"glow": 0.3, "glowColor": "#66803050", "blur": 14, "shadowY": 4}),
    particles("Petals", 14, 14, 216, 208, kind="image", image="asset:petal", direction="down", rate=1.5, size=11, speed=16, beatBurst=True,
              burstCount=2),
    frame("String", 285, 10, 2, 20, shape="rect", radius=1, fillType="solid", fill="#e6c8352b", strokeType="none"),
    frame("Paper", 238, 28, 96, 184, shape="rect", radius=2, fillType="linear", angle=90, fill="#fff3ecdc", fill2=PAPER, fill3="#ffefe6d2",
          strokeType="none", fx={"glow": 0.35, "glowColor": "#59501a2a", "blur": 8, "shadowX": 2, "shadowY": 3}),
    frame("Fold", 238, 28, 96, 14, shape="custom", path="M0 0 H96 V9 L48 14 L0 9 Z", viewBox="0 0 96 14", fillType="solid",
          fill="#14501a2a", strokeType="none"),
    text("Title", 268, 86, 92, 24, "{title}", font=SERIF, size=16, weight="700", color=SUMI, rotation=90, transition="fade"),
    text("Artist", 244, 90, 92, 16, "{artist}", font=SOFT, size=11, weight="600", color="#ff7a5a5e", rotation=90, transition="fade"),
    progress("Red line", 222, 94, 92, 8, style="line", thickness=2, color=SEAL_RED, color2=SEAL_RED, track="#24c8352b", knob=False,
             rotation=90),
    cover("Seal", 270, 150, 32, 32, shape="rounded", radius=3, borderWidth=2, borderColor=SEAL_RED, transition="fade",
          **blank("neco", "#fff8ddd4", SEAL_RED, accent=SEAL_RED, base="#fffbece6")),
    button("Previous", 246, 188, 20, "previous", style="plain", color=SUMI, iconScale=0.6),
    button("Play / pause", 274, 186, 24, "playpause", style="outline", color=SUMI, iconScale=0.5),
    button("Next", 306, 188, 20, "next", style="plain", color=SUMI, iconScale=0.6),
], window={"songChange": "none", "clickEffect": "hearts", "clickColor": "#ccff8fb3"},
     assets={"sakura": photo("sakura.jpg"), "petal": svg_uri(PETAL)})

# 24 ─ Tombstone (an old stone in the grass under the moon; id "spooky") ─────────────────────
# The song is carved in the stone under the album art's oval portrait, the time played and the
# length are its dates, the controls are carved at its foot, little ghosts bob up on the beat and
# the grass line along the ground fills in as the song goes.
STONE_INK, STONE_LIGHT = "#ff34373f", "#8cd6dae2"


def tombstone(w, h, arch=0.42):
    """A headstone with a round-arched top."""
    a = w * arch
    return "M0 %g V%g C0 %g %g 0 %g 0 C%g 0 %g %g %g %g V%g Z" % (h, a, a * 0.35, w * 0.2, w / 2, w * 0.8, w, a * 0.35, w, a, h)


def grass(w, h, r, step=7):
    """A strip of grass with tufts of blades along its top, its bottom corners rounded by r like the
    night's."""
    import random
    rnd = random.Random(3)
    d = "M0 %g" % (h * 0.55)
    x = 0
    while x < w:
        d += " L%.1f %.1f L%.1f %.1f" % (x + step * 0.5, rnd.uniform(0, h * 0.45), min(w, x + step), h * 0.55)
        x += step
    return d + " L%g %g A%g %g 0 0 1 %g %g H%g A%g %g 0 0 1 0 %g Z" % (w, h - r, r, r, w - r, h, r, r, r, h - r)


GHOST = {"type": "float", "speed": 0.5, "amount": 1}
skin("spooky", "Tombstone", "An old tombstone in the grass under the moon: the song is carved under the album art's oval portrait, the time played and the length are its dates and little ghosts bob up on the beat.",
     ["cute"], 280, 252, [
    frame("Night", 10, 10, 260, 232, shape="rect", radius=18, fillType="linear", angle=180, fill="#ff0e1828", fill2="#ff1f2e3f", strokeType="none",
          fx={"glow": 0.4, "glowColor": "#99000000", "blur": 14, "shadowY": 5}),
    frame("Stars", 20, 18, 240, 60, shape="custom", path=star_dots(240, 60, 12, seed=11), viewBox="0 0 240 60", fillType="solid",
          fill="#99e6ecff", strokeType="none"),
    frame("Moon", 212, 24, 34, 34, shape="circle", fillType="radial", fill="#fff7eecb", fill2="#ffe3d39a", strokeType="none",
          fx={"glow": 0.55, "glowColor": "#80f3e7bd", "blur": 16}),
    frame("Fog", 10, 170, 260, 40, shape="rect", radius=0, fillType="linear", angle=180, fill="#00c8d4e6", fill2="#33c8d4e6", strokeType="none"),
    frame("Stone", 72, 40, 136, 172, shape="custom", path=tombstone(136, 172), viewBox="0 0 136 172", fillType="linear", angle=160,
          fill="#ff9aa1ab", fill2="#ff5f6570", strokeType="none", bevel=0.55, bevelSize=6,
          fx={"glow": 0.35, "glowColor": "#99000000", "blur": 10, "shadowX": 3, "shadowY": 3}),
    frame("Portrait rim", 113, 58, 54, 62, shape="circle", fillType="none", stroke="#ff4a4f58", strokeWidth=2, bevel=0.5, bevelStyle="sunken",
          bevelSize=2),
    cover("Portrait", 117, 62, 46, 54, shape="circle", transition="fade",
          **blank("neco", "#ffd9d4c3", "#ff3a3530", accent="#ff6b665c", base="#ffece8db")),
    text("Title", 86, 124, 108, 19, "{title}", font=SERIF, size=14, weight="700", align="center", color=STONE_INK, outline="sunken",
         outlineColor=STONE_LIGHT, transition="fade"),
    text("Artist", 86, 143, 108, 15, "{artist}", font=SERIF, size=10, italic=True, align="center", color=STONE_INK, outline="sunken",
         outlineColor=STONE_LIGHT, transition="fade"),
    text("Dates", 86, 158, 108, 14, "{position} – {duration}", font=SERIF, size=10, align="center", color=STONE_INK, outline="sunken",
         outlineColor=STONE_LIGHT, transition="none"),
    button("Previous", 108, 176, 20, "previous", style="plain", color=STONE_INK, iconScale=0.6),
    button("Play / pause", 130, 174, 24, "playpause", style="plain", color=STONE_INK, iconScale=0.7),
    button("Next", 156, 176, 20, "next", style="plain", color=STONE_INK, iconScale=0.6),
    sticker("Ghost", 34, 112, 24, 26, "builtin:ghost", color="#d9eef2ff", opacity=0.85, anim=GHOST,
            react={"source": "beat", "bounce": 10, "opacity": 0.3}),
    sticker("Ghost 2", 222, 96, 20, 22, "builtin:ghost", color="#bfeef2ff", opacity=0.75, anim=dict(GHOST, speed=0.4),
            react={"source": "beat", "bounce": 14, "opacity": 0.3}),
    sticker("Ghost 3", 46, 64, 16, 18, "builtin:ghost", color="#99eef2ff", opacity=0.6, anim=dict(GHOST, speed=0.65),
            react={"source": "bass", "bounce": 8}),
    frame("Grass", 10, 196, 260, 46, shape="custom", path=grass(260, 46, 18), viewBox="0 0 260 46", fillType="linear", angle=180,
          fill="#ff23402a", fill2="#ff142619", strokeType="none"),
    progress("Grass line", 26, 214, 228, 12, style="wave", thickness=3, color="#ff8cc25e", track="#2e8cc25e", knob=False),
], window={"songChange": "none", "clickEffect": "ring", "clickColor": "#99eef2ff"})

# 25 ─ Milk Carton (a gable-top carton of strawberry milk; id "strawberry-milk") ───────────────
# The album art is the round picture on the front, the song is printed under it, the pink milk
# rises in the little window on the side as the song plays, and there's a striped straw with a bow.
MILK_PINK, MILK_INK, CARTON = "#ffff8fae", "#ffa8385a", "#fffffdf9"
STRAW = "M0 0 H8 V76 H0 Z"
STRAW_STRIPES = " ".join("M0 %d L8 %d V%d L0 %d Z" % (y, y - 5, y + 1, y + 6) for y in range(4, 76, 12))


def wave_top(w, h, n=4, a=4):
    """A band whose top edge is a soft wave (milk), flat at the bottom."""
    step = w / n
    d = "M0 %g" % a
    for i in range(n):
        x = i * step
        d += " Q%.1f %g %.1f %g Q%.1f %g %.1f %g" % (x + step / 4, 0, x + step / 2, a, x + step * 3 / 4, 2 * a, x + step, a)
    return d + " V%g H0 Z" % h


skin("strawberry-milk", "Milk Carton", "A carton of strawberry milk: the album art is the picture on the front, the song is printed under it and the pink milk rises in the window on its side as the song plays.",
     ["cute"], 200, 264, [
    frame("Shadow", 36, 236, 150, 16, shape="circle", fillType="radial", fill="#4d5a2a3a", fill2="#005a2a3a", strokeType="none"),
    frame("Side", 152, 76, 26, 168, shape="rect", radius=0, fillType="linear", angle=90, fill="#ffefe3e6", fill2="#ffdcc9ce", strokeType="none"),
    frame("Gable end", 152, 34, 26, 42, shape="custom", path="M0 0 L26 30 V42 H0 Z", viewBox="0 0 26 42", fillType="linear", angle=90,
          fill="#ffe8d9dd", fill2="#ffd3bfc5", strokeType="none"),
    frame("Front", 46, 76, 106, 168, shape="rect", radius=0, fillType="linear", angle=90, fill="#fff6f1ee", fill2=CARTON, strokeType="none",
          fx={"glow": 0.25, "glowColor": "#335a2a3a", "blur": 6, "shadowY": 2}),
    frame("Roof", 46, 34, 106, 42, shape="custom", path="M0 42 L8 0 H106 V42 Z", viewBox="0 0 106 42", fillType="linear", angle=180,
          fill="#ffffeef2", fill2="#fffbe1e7", strokeType="none"),
    frame("Fin", 52, 24, 128, 11, shape="rect", radius=2, fillType="linear", angle=180, fill=CARTON, fill2="#ffe9dadf", strokeType="none"),
    frame("Straw", 140, 2, 8, 76, shape="custom", path=STRAW, viewBox="0 0 8 76", fillType="solid", fill=CARTON, stroke="#33a8385a",
          strokeWidth=0.5, rotation=24),
    frame("Straw stripes", 140, 2, 8, 76, shape="custom", path=STRAW_STRIPES, viewBox="0 0 8 76", fillType="solid", fill="#ffff6f91",
          strokeType="none", rotation=24),
    sticker("Bow", 88, 12, 36, 26, "builtin:bow", color="#ffff6f91", anim={"type": "wiggle", "speed": 0.35, "amount": 0.4}),
    frame("Strawberry", 92, 48, 16, 18, shape="custom", path="M8 18 C2 14 0 9 1.5 6 C3 4 6 4.5 8 5.5 C10 4.5 13 4 14.5 6 C16 9 14 14 8 18 Z",
          viewBox="0 0 16 18", fillType="solid", fill="#ffff5577", strokeType="none"),
    frame("Leaves", 92, 44, 16, 10, shape="custom", path="M8 8 L3 4 L7 5 L8 0 L9 5 L13 4 Z", viewBox="0 0 16 10", fillType="solid",
          fill="#ff6fbf6a", strokeType="none"),
    cover("Picture", 70, 86, 58, 58, shape="circle", borderWidth=3, borderColor=MILK_PINK, transition="zoom",
          **blank("neco", "#ffffd6e1", MILK_INK, accent="#ffff8fae", base="#ffffe8ee")),
    text("Title", 52, 150, 94, 20, "{title}", font=ROUND, size=15, weight="600", align="center", color=MILK_INK, transition="slide"),
    text("Artist", 52, 170, 94, 15, "{artist}", font=ROUND, size=11, align="center", color="#ffd07d98", transition="slide"),
    frame("Milk band", 46, 192, 106, 52, shape="custom", path=wave_top(106, 52), viewBox="0 0 106 52", fillType="linear", angle=180,
          fill=MILK_PINK, fill2="#fff26d92", strokeType="none"),
    button("Previous", 57, 210, 22, "previous", style="plain", color=CARTON, iconScale=0.6),
    button("Play / pause", 85, 207, 28, "playpause", style="circle", bg=CARTON, color="#fff26d92", iconScale=0.5, press="bounce"),
    button("Next", 119, 210, 22, "next", style="plain", color=CARTON, iconScale=0.6),
    frame("Window", 158, 100, 14, 124, shape="rect", radius=7, fillType="solid", fill="#ffffffff", stroke="#ffd3bfc5", strokeWidth=1.5),
    progress("Milk level", 105, 156, 120, 12, style="bar", thickness=10, color="#fff26d92", color2=MILK_PINK, track="#00000000", knob=False,
             rotation=-90),
], window={"songChange": "jelly", "songChangeStrength": 0.6, "clickEffect": "hearts", "clickColor": "#ccff8fae"})

# 26 ─ Terminal (a system-info readout; its own text buttons are the window buttons) ─────────
# The kind of readout a terminal prints about the machine, here about the song: Neco drawn in
# ASCII on the left, "title:", "artist:", "album:" and "time:" on the right, a block bar for the
# progress. The title bar's [_] [≡] [x] shrink the player, open its menu and hide it.
T1, T_TEXT, T_DIM = "#ff5fd35f", "#ffd6f5d6", "#ff6b7d6b"
NECO_ASCII = ["  /\\_/\\", " ( -.- )", " /  ~  \\", "( |   | )", " (_)-(_)~~"]
T_ROWS = [("title:", "{title}"), ("artist:", "{artist}"), ("album:", "{album}"), ("time:", "{position} / {duration}")]
skin("terminal", "Terminal", "A system-info readout for the song: Neco in ASCII art, the title, artist, album and time beside it. [_] [≡] [x] shrink, open the menu and hide.",
     ["retro", "minimal"], 380, 184, [
    frame("Window", 10, 10, 360, 164, shape="rect", radius=8, fillType="solid", fill="#f50c0f0c", stroke="#ff2b3a2b", strokeWidth=1.5,
          fx={"glow": 0.35, "glowColor": "#88000000", "shadowY": 4}),
    frame("Title bar", 11, 11, 358, 22, shape="rect", radius=7, corners=[7, 7, 0, 0], fillType="solid", fill="#ff161b16", strokeType="none"),
    text("Path", 20, 14, 180, 16, "neco@music: ~", font=MONO, size=11, color=T_DIM, transition="none", overflow="elide"),
    text("Minimize", 284, 14, 24, 16, "[_]", font=MONO, size=11, align="center", color=T_DIM, transition="none", click="collapse"),
    text("Menu", 310, 14, 24, 16, "[≡]", font=MONO, size=11, align="center", color=T_DIM, transition="none", click="menu"),
    text("Close", 336, 14, 24, 16, "[x]", font=MONO, size=11, align="center", color=T_DIM, transition="none", click="hide"),
    text("Prompt", 26, 38, 120, 16, "$ necofetch", font=MONO, size=12, color=T1, transition="none", overflow="elide", pin=LEFT_MID),
    *[text("Neco", 26, 60 + 15 * i, 84, 15, line, font=MONO, size=12, weight="700", color=T1, transition="none", overflow="elide", pin=LEFT_MID)
      for i, line in enumerate(NECO_ASCII)],
    *[text(label.rstrip(":").capitalize() + " label", 122, 58 + 16 * i, 58, 16, label, font=MONO, size=12, weight="700", color=T1,
           transition="none", pin=LEFT_MID) for i, (label, _) in enumerate(T_ROWS)],
    *[text(label.rstrip(":").capitalize(), 182, 58 + 16 * i, 172, 16, value, font=MONO, size=12, color=T_TEXT,
           transition="typewriter" if i < 3 else "none", overflow="elide" if i == 3 else "marquee", pin=FILL_X) for i, (label, value) in enumerate(T_ROWS)],
    progress("Progress", 122, 124, 232, 8, style="segments", thickness=8, color=T1, track="#1f5fd35f", pin=FILL_X),
    button("Previous", 122, 136, 20, "previous", style="plain", color="#bb5fd35f", iconScale=0.8, pin=LEFT_MID),
    button("Play / pause", 146, 134, 24, "playpause", style="plain", color=T1, iconScale=0.85, pin=LEFT_MID),
    button("Next", 174, 136, 20, "next", style="plain", color="#bb5fd35f", iconScale=0.8, pin=LEFT_MID),
    text("Cursor", 26, 136, 12, 18, "▋", font=MONO, size=12, color=T1, transition="none", anim={"type": "blink", "speed": 0.5, "amount": 1},
         pin=LEFT_MID),
], window={"chrome": "never"})

# 27 ─ Tiny Pill (free width) ───────────────────────────────────────────────────────────────
skin("tiny-pill", "Tiny Pill", "Teeny tiny: the controls only show up when the mouse comes by. Drag the edge to widen it.",
     ["minimal"], 308, 76, [
    frame("Pill", 8, 8, 292, 60, shape="rect", radius=9999, fillType="solid", fill="#eb131219", stroke="#26ffffff", strokeWidth=1,
          fx={"glow": 0.3, "glowColor": "#99000000", "shadowY": 3}, pin=STRETCH),
    cover("Album art", 18, 18, 40, 40, shape="circle", spin=True, spinSeconds=8, pin=LEFT_MID,
          **blank("vinyl", "#ff131219", "#ff2a1430", accent="#ffff8fc7")),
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

# 28 ─ Seven-Inch Single (a kraft sleeve, the record half out of it; id "album-card") ─────────
# The album art is the record's label, spinning at 45; the yellow adapter in its middle plays and
# pauses. The progress runs around the label like the needle's way in.
KRAFT, KRAFT_INK = "#ffc9a878", "#ff4a3520"


def sleeve_path(s, r):
    """A square sleeve with a die-cut round hole in the middle (the hole is a second, inner loop)."""
    c = s / 2
    return "M0 0 H%g V%g H0 Z M%g %g A%g %g 0 1 0 %g %g A%g %g 0 1 0 %g %g Z" % (s, s, c - r, c, r, r, c + r, c, r, r, c - r, c)


skin("album-card", "Seven-Inch Single", "A kraft paper sleeve with the record half out of it: the album art is the label, spinning at 45, and the yellow adapter in its middle plays and pauses.",
     ["retro", "chill"], 388, 236, [
    frame("Record", 180, 20, 196, 196, shape="circle", fillType="conic", fill="#ff141414", fill2="#ff3c3c3e", fill3="#ff141414", angle=40,
          stroke="#ff050505", strokeWidth=1, fx={"glow": 0.35, "glowColor": "#73000000", "blur": 10, "shadowY": 4}),
    frame("Grooves", 194, 34, 168, 168, shape="circle", fillType="none", stroke="#14ffffff", strokeWidth=1),
    frame("Grooves 2", 210, 50, 136, 136, shape="circle", fillType="none", stroke="#12ffffff", strokeWidth=1),
    progress("Progress", 230, 70, 96, 96, style="ring", thickness=3, color=KRAFT, track="#1fffffff", knob=False),
    cover("Label", 236, 76, 84, 84, shape="circle", spin=True, spinSeconds=1.33,
          **blank("vinyl", "#ffd8432f", "#fff7ead2", accent="#ffd8432f", base="#ff141414")),
    button("Play / pause", 263, 103, 30, "playpause", style="circle", bg="#fff5c542", color=KRAFT_INK, iconScale=0.5,
           fx={"glow": 0.3, "glowColor": "#66000000", "blur": 4, "shadowY": 1}),
    # Through the hole: the back of the sleeve inside, in its own shadow.
    frame("Inside the sleeve", 72, 78, 80, 80, shape="circle", fillType="linear", angle=160, fill="#ff8a6c44", fill2="#ffbf9b6a",
          strokeType="none", bevel=0.8, bevelStyle="sunken", bevelSize=7),
    frame("Sleeve", 12, 18, 200, 200, shape="custom", path=sleeve_path(200, 40), viewBox="0 0 200 200", fillType="linear", angle=160,
          fill="#ffd3b486", fill2="#ffc29f6e", stroke="#ffa1825a", strokeWidth=1,
          fx={"glow": 0.4, "glowColor": "#80000000", "blur": 12, "shadowX": 3, "shadowY": 3}),
    frame("Sticker", 28, 32, 168, 44, shape="rect", radius=3, fillType="solid", fill="#fff8f1df", strokeType="none", rotation=-2,
          fx={"glow": 0.2, "glowColor": "#40000000", "blur": 3, "shadowY": 1}),
    text("Title", 38, 35, 148, 22, "{title}", font=SERIF, size=15, weight="700", italic=True, color=KRAFT_INK, rotation=-2),
    text("Artist", 38, 55, 148, 18, "{artist}", font=SERIF, size=12, italic=True, color="#ff8a6a46", rotation=-2),
    button("Previous", 70, 174, 24, "previous", style="plain", color=KRAFT_INK, iconScale=0.6),
    button("Like", 100, 174, 24, "like", style="plain", color=KRAFT_INK, activeColor="#ffd8432f", iconScale=0.6, press="bounce"),
    button("Next", 130, 174, 24, "next", style="plain", color=KRAFT_INK, iconScale=0.6),
], window={"songChange": "none", "clickEffect": "none"})

# Lyrics Card (resizes freely) ─────────────────────────────────────────────────────────────
# Sing along: synced lyrics scrolling over the blurred album art; the line being sung
# lights up word by word. The song itself is a small header, the controls a single button.
skin("lyrics-card", "Lyrics Card", "Sing along: the lyrics of the song like a lyric sheet over its blurred album art, lighting up as they are sung. Turn lyrics on in Settings → Music.",
     ["chill", "minimal", "lyrics"], 380, 240, [
    frame("Card", 10, 10, 360, 220, shape="rect", radius=26, fillType="cover", fillBlur=0.95, fillDim=0.58, stroke="auto:light/22",
          strokeWidth=1, fx={"glow": 0.45, "glowColor": "#aa000000", "shadowY": 6}),
    cover("Album art", 26, 26, 46, 46, shape="rounded", radius=11, **blank("neco", "#ff4a2a48", "#ffffc4dd", accent="#ffff8fc7"), fx={"glow": 0.35, "glowColor": "auto:dark/90", "shadowY": 2}),
    text("Title", 84, 29, 206, 21, "{title}", size=15, weight="700", font=GROTESK, color="#ffffffff"),
    text("Artist", 84, 50, 206, 18, "{artist}", size=12, font=GROTESK, color="auto:light/75"),
    button("Play / pause", 318, 31, 36, "playpause", style="circle", bg="#ffffffff", color="auto:dark",
           fx={"glow": 0.3, "glowColor": "#66000000"}),
    # A lyric sheet, not a stage: every line the same size, flush left on the art's edge, the line
    # being sung on top in full white as it is sung, the ones to come below it, dimmer (a line
    # already sung would only show the end of its last row up there).
    lyrics("Lyrics", 26, 86, 328, 102, linesBefore=0, linesAfter=3, font=GROTESK, size=17, weight="700", color="#b3ffffff",
           otherColor="#66ffffff", pastColor="#40ffffff", otherScale=1, align="left", overflow="wrap", focus="upper", lineSpacing=0.3,
           distanceDim=0.3, highlight="auto", karaokeColor="#ffffffff"),
    progress("Progress", 32, 200, 316, 14, style="line", thickness=3, color="auto:light", color2="auto:light", track="auto:light/20",
             knob=True, knobColor="#ffffffff", knobSize=1.2),
], window={"songChange": "pulse", "songChangeStrength": 0.6})

# 29 ─ Lava Lamp (portrait) ─────────────────────────────────────────────────────────────────
# A real lamp: a gold cap, a tapered glass of blue water with warm wax drifting in it (the album art
# floats up through it as one more blob, a pool of wax waits at the bottom) and a flared gold base
# with the song and the controls on it.
LAMP_GOLD = dict(fillType="linear", angle=90, fill="#ff8a6420", fill2="#fff4d891", fill3="#ff94701f", strokeType="none")
LAMP_INK, WAX, WAX2 = "#ff3a2508", "#ffff5e3a", "#ffffa53d"
LAMP_CAP = "M13 0 H43 C46 0 47 2 47.6 4 L56 24 H0 L8.4 4 C9 2 10 0 13 0 Z"                      # 56 × 24
LAMP_GLASS = "M30 0 H86 C96 40 116 78 116 100 C116 120 111 132 108 138 H8 C5 132 0 120 0 100 C0 78 20 40 30 0 Z"  # 116 × 138
LAMP_BASE = "M30 0 H130 L157 76 Q160 86 150 86 H10 Q0 86 3 76 Z"                             # 160 × 86
skin("lava-lamp", "Lava Lamp", "A lava lamp: warm wax drifts and swells with the music in a tapered glass, the album art floats up through it, and the song is on its gold base.",
     ["chill", "retro"], 188, 264, [
    frame("Glass", 36, 32, 116, 138, shape="custom", path=LAMP_GLASS, viewBox="0 0 116 138", fillType="linear", angle=180, fill="#ff123a50",
          fill2="#ff1f6f7d", stroke="#59ffffff", strokeWidth=1, gloss=0.25, glossSize=0.5,
          fx={"glow": 0.35, "glowColor": "#73ff7a3d", "blur": 16}),
    frame("Wax pool", 50, 150, 88, 22, shape="circle", fillType="linear", angle=180, fill=WAX2, fill2=WAX, strokeType="none"),
    liquid("Lava", 60, 54, 68, 104, color=WAX, color2=WAX2, blobs=5, size=0.9, speed=0.6, react=0.55),
    cover("Album art", 70, 76, 48, 48, shape="circle", transition="fade", **blank("wax", WAX, "#ffc8281e", accent="#ffffd23d"), anim={"type": "float", "speed": 0.35, "amount": 1.2},
          fx={"glow": 0.4, "glowColor": "#b3ff7a3d", "blur": 10}),
    frame("Cap", 66, 8, 56, 24, shape="custom", path=LAMP_CAP, viewBox="0 0 56 24", **LAMP_GOLD),
    frame("Base", 14, 170, 160, 86, shape="custom", path=LAMP_BASE, viewBox="0 0 160 86", **LAMP_GOLD,
          fx={"glow": 0.35, "glowColor": "#66000000", "blur": 10, "shadowY": 4}),
    frame("Collar", 42, 166, 104, 8, shape="rect", radius=3, **LAMP_GOLD),
    text("Title", 44, 178, 100, 20, "{title}", font=GROTESK, size=14, weight="800", align="center", color=LAMP_INK, transition="fade"),
    text("Artist", 42, 197, 104, 16, "{artist}", font=GROTESK, size=11, weight="600", align="center", color="#cc3a2508", transition="fade"),
    progress("Progress", 46, 215, 96, 8, style="line", thickness=2, color=LAMP_INK, color2=LAMP_INK, track="#333a2508", knob=False),
    *controls(53, 225, LAMP_INK, play_bg=LAMP_INK, play_color="#fff4d891", small=22, big=26),
], window={"songChange": "none", "clickEffect": "glow", "clickColor": "#ccffa53d"})

# 30 ─ Jelly (a layered jelly on a plate; id "jelly") ──────────────────────────────────────
# Lemon, lime and strawberry layers turned out of a fluted mould. The whole jelly wobbles with
# the bass (every layer shares one box, so they sway as one), the album art is the cherry on
# top, and a soft spectrum shimmers through the middle layer.
JELLY_W, JELLY_H = 124, 92


def jelly_outline_x(y, w=JELLY_W, h=JELLY_H, top=14):
    """Left edge of the mould's sides at height y (the sides lean in towards the top)."""
    return top * (1 - y / h)


def jelly_band(y0, y1, w=JELLY_W, h=JELLY_H, dome=10):
    """One layer of the jelly between heights y0 and y1, with a rounded top when it starts at 0."""
    l0, l1 = jelly_outline_x(max(y0, dome)), jelly_outline_x(y1)
    if y0 == 0:
        start = "M%g %g Q%g 0 %g 0 H%g Q%g 0 %g %g" % (l0, dome, l0, l0 + dome * 1.6, w - l0 - dome * 1.6, w - l0, w - l0, dome)
    else:
        start = "M%g %g H%g" % (l0, y0, w - l0)
    bottom = "Q%g %g %g %g H%g Q%g %g %g %g" % (w, y1, w - 6, y1, 6, 0, y1, l1, y1 - 6) if y1 == h else "L%g %g H%g" % (w - l1, y1, l1)
    if y1 == h:
        return start + " L%g %g %s Z" % (w - l1, y1 - 6, bottom)
    return start + " %s Z" % bottom


def jelly_flutes(w=JELLY_W, h=JELLY_H):
    """Highlights down the ridges the mould left."""
    d = []
    for f in (0.2, 0.4, 0.6, 0.8):
        xt, xb = jelly_outline_x(14) + (w - 2 * jelly_outline_x(14)) * f, w * f
        d.append("M%.1f 16 L%.1f %g" % (xt, xb, h - 8))
    return " ".join(d)


def gingham(w, h, step=20, across=False):
    """Bands of a gingham cloth, down (or across) a w × h box; drawn both ways the crossings come
    out darker, like woven checks."""
    if across:
        return " ".join("M0 %g H%g v%g H0 Z" % (y, w, step / 2) for y in range(4, int(h) - 4, step))
    return " ".join("M%g 0 h%g V%g h-%g Z" % (x, step / 2, h, step / 2) for x in range(4, int(w) - 4, step))


WOBBLE = {"type": "sway", "speed": 0.9, "amount": 0.5, "beatSync": True}
JBOX = (58, 56, JELLY_W, JELLY_H)
skin("jelly", "Jelly", "A layered jelly on a plate: lemon, lime and strawberry. It wobbles with the bass, and the album art is the cherry on top.",
     ["cute"], 240, 264, [
    frame("Placemat", 10, 10, 220, 244, shape="rect", radius=14, fillType="solid", fill="#fffff4f6", stroke="#fff3cfd9", strokeWidth=1,
          fx={"glow": 0.3, "glowColor": "#4d5a2f4a", "blur": 12, "shadowY": 4}),
    frame("Gingham", 20, 20, 200, 224, shape="custom", path=gingham(200, 224), viewBox="0 0 200 224", fillType="solid", fill="#14e8344e",
          strokeType="none"),
    frame("Gingham across", 20, 20, 200, 224, shape="custom", path=gingham(200, 224, across=True), viewBox="0 0 200 224",
          fillType="solid", fill="#14e8344e", strokeType="none"),
    frame("Plate", 22, 132, 196, 36, shape="circle", fillType="radial", fill="#fffdfcff", fill2="#ffe3dff0", stroke="#ffd2cce3", strokeWidth=1,
          fx={"glow": 0.3, "glowColor": "#4d3a2a66", "blur": 10, "shadowY": 4}),
    frame("Plate well", 44, 138, 152, 24, shape="circle", fillType="none", stroke="#ffe9e5f3", strokeWidth=1.5),
    frame("Strawberry", *JBOX, shape="custom", path=jelly_band(60, JELLY_H), viewBox="0 0 %d %d" % (JELLY_W, JELLY_H), fillType="linear",
          angle=180, fill="#f2f0566a", fill2="#f2c8304a", strokeType="none", anim=WOBBLE),
    frame("Lime", *JBOX, shape="custom", path=jelly_band(30, 60), viewBox="0 0 %d %d" % (JELLY_W, JELLY_H), fillType="linear", angle=180,
          fill="#e6a8e070", fill2="#e670c046", strokeType="none", anim=WOBBLE),
    frame("Lemon", *JBOX, shape="custom", path=jelly_band(0, 30), viewBox="0 0 %d %d" % (JELLY_W, JELLY_H), fillType="linear", angle=180,
          fill="#e6fff19a", fill2="#e6ffd84a", strokeType="none", anim=WOBBLE),
    viz("Shimmer", JBOX[0] + 22, JBOX[1], JELLY_W - 44, JELLY_H, style="mirror", bands=12, color="#59ffffff", color2="#1affffff", gap=0.55, roundness=1, gain=0.45, anim=WOBBLE),
    frame("Flutes", *JBOX, shape="custom", path=jelly_flutes(), viewBox="0 0 %d %d" % (JELLY_W, JELLY_H), fillType="none",
          stroke="#47ffffff", strokeWidth=2, anim=WOBBLE),
    frame("Stem", 118, 16, 22, 20, shape="custom", path="M2 20 C4 11 10 5 20 2", viewBox="0 0 22 20", fillType="none", stroke="#ff4d7a2a",
          strokeWidth=2.5, anim=dict(WOBBLE, amount=0.9)),
    cover("Cherry", 100, 26, 38, 38, shape="circle", gloss=0.55, borderWidth=2, borderColor="#ffc81e3c", transition="zoom",
          **blank("neco", "#ffe8344e", "#ff5c0716", accent="#ffffffff", base="#ffff6b80"), anim=dict(WOBBLE, amount=0.9)),
    text("Title", 26, 172, 188, 22, "{title}", font=ROUND, size=16, weight="600", align="center", color="#ff5a2f4a"),
    text("Artist", 26, 193, 188, 17, "{artist}", font=ROUND, size=12, align="center", color="#ffa07a92"),
    button("Like", 26, 212, 24, "like", style="plain", color="#ffc79bb3", activeColor="#ffe8344e", iconScale=0.6, press="bounce"),
    *controls(74, 210, "#ffa07a92", play_bg="#ffe8344e", play_color="#ffffffff", small=24, big=28, gap=8),
    volume("Volume", 190, 212, 24, style="bubble", direction="up", color="#ffc79bb3", bg="#1ae8344e", fillColor="#ffe8344e",
           track="#26e8344e", length=110),
], window={"songChange": "jelly"})

# 31 ─ Instant Photo (portrait; id "polaroid") ──────────────────────────────────────────────
# The album as an instant photo taped to the wall, the song written on the white strip under it
# in marker, a little crooked, underlined as far as the song has played.
MARKER = "#ff23233a"
skin("polaroid", "Instant Photo", "An instant photo of the album, the song written under it in marker. Hover the photo for the controls.",
     ["cute", "retro"], 216, 264, [
    frame("Paper", 10, 12, 196, 244, shape="rect", radius=4, fillType="linear", angle=180, fill="#fffffdf8", fill2="#fff4f0e8",
          stroke="#ffe6e0d4", strokeWidth=1, fx={"glow": 0.35, "glowColor": "#66000000", "shadowY": 5}),
    frame("Tape", 80, 2, 56, 20, shape="rect", radius=2, fillType="solid", fill="#a6f3e3b8", strokeType="none", rotation=-4),
    cover("Photo", 30, 28, 156, 156, shape="rounded", radius=2, **blank("instant", "#fff2e6d0", "#ff3a2a2a", accent="#fff2c79a")),
    frame("Hover veil", 30, 28, 156, 156, shape="rect", radius=2, fillType="solid", fill="#59000000", strokeType="none", show="hover"),
    button("Previous", 46, 91, 30, "previous", style="plain", color="#ffffffff", show="hover"),
    button("Play / pause", 86, 84, 44, "playpause", style="circle", bg="#e6ffffff", color="#ff2f2a40", show="hover"),
    button("Next", 140, 91, 30, "next", style="plain", color="#ffffffff", show="hover"),
    button("Like", 152, 36, 26, "like", style="plain", color="#ffffffff", activeColor="#ffff6f91", show="hover"),
    text("Title", 28, 192, 160, 24, "{title}", font=COMIC, size=18, weight="700", align="center", color=MARKER, rotation=-2, transition="fade"),
    progress("Progress", 46, 215, 124, 6, style="line", thickness=2, color="#b323233a", color2="#b323233a", track="#00000000", knob=False,
             rotation=-2),
    text("Artist", 28, 221, 160, 18, "{artist}", font=COMIC, size=13, weight="700", align="center", color="#cc23233a", rotation=-2, transition="fade"),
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
    volume("Volume knob", 30, 188, 34, style="knob", color=BROWN, bg=CREAM, fillColor=RED, track="#334a1d14", length=120),
    button("Previous", 76, 191, 28, "previous", style="plain", color=CREAM),
    button("Play / pause", 112, 185, 40, "playpause", style="circle", bg=CREAM, color=RED),
    button("Next", 160, 191, 28, "next", style="plain", color=CREAM),
    button("Like", 200, 188, 34, "like", style="circle", bg=CREAM, color=RED, activeColor=RED),
])

# 33 ─ Square Widget ────────────────────────────────────────────────────────────────────────
skin("square-widget", "Square Widget", "A home-screen style square: the art, like and volume beside it, over the art's own colors.",
     ["minimal"], 248, 248, [
    frame("Widget", 10, 10, 228, 228, shape="rect", radius=30, fillType="cover", fillBlur=0.85, fillDim=0.5, stroke="auto:light/25",
          strokeWidth=1, fx={"glow": 0.45, "glowColor": "#aa000000", "shadowY": 6}),
    cover("Album art", 26, 26, 92, 92, shape="rounded", radius=18, **blank("dusk", "#ff5a2a4a", "#ff2a1430", accent="#ffffb07c"), fx={"glow": 0.35, "glowColor": "auto:dark/90", "shadowY": 3}),
    button("Like", 196, 26, 26, "like", style="plain", color="auto:light/85", activeColor="auto:light"),
    volume("Volume", 132, 94, 24, w=90, style="slider", direction="right", color="auto:light/85", bg="#33000000", fillColor="auto:light", track="auto:light/25"),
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
    # Skipping songs is opening the curtains the other way: an arrow on each side of the window.
    button("Previous", 26, 64, 22, "previous", style="plain", color="#ffe28aa2"),
    button("Next", 192, 64, 22, "next", style="plain", color="#ffe28aa2"),
    text("Title", 28, 138, 140, 22, "{title}", font=ROUND, size=16, weight="600", color="#ff6b3b55"),
    text("Artist", 28, 160, 140, 17, "{artist}", font=ROUND, size=12, color="#ffc27a96"),
    button("Play / pause", 176, 140, 36, "playpause", style="circle", bg=PINK, color="#ffffffff", iconScale=0.5, press="squish"),
    button("Like", 188, 186, 26, "like", style="plain", color="#ffe28aa2", activeColor="#ffff5c93"),
    text("Time", 60, 190, 120, 18, "{position} / {duration}", font=ROUND, size=11, align="center", color="#ffc27a96", transition="none"),
    volume("Volume", 26, 186, 26, style="bubble", direction="up", color="#ffe28aa2", bg="#1aff94bd", fillColor=PINK, track="#26ff94bd", length=90),
])

# 35 ─ Woofer (a speaker cabinet seen from the front; id "pulse") ───────────────────────────
# The cone pumps with the bass and the album art is its dust cap. A brushed badge carries the
# song, the power light blinks on the beat and the buttons sit beside the badge.
WOOF_ORANGE, ALU_INK = "#ffff7a2f", "#ff23252b"
PUMP = {"source": "bass", "scale": 0.07}
WC = (126, 108)    # the woofer's center


def woofer_ring(r, name, **p):
    return frame(name, WC[0] - r, WC[1] - r, 2 * r, 2 * r, shape="circle", **p)


def bolts(r, n=6, s=7):
    import math
    return [frame("Bolt", WC[0] + r * math.cos(2 * math.pi * (k + 0.5) / n) - s / 2, WC[1] + r * math.sin(2 * math.pi * (k + 0.5) / n) - s / 2,
                  s, s, shape="circle", fillType="radial", fill="#ff5a5d66", fill2="#ff15161a", strokeType="none") for k in range(n)]


skin("pulse", "Woofer", "A speaker cabinet from the front: the cone pumps with the bass, the album art is its dust cap and the power light blinks on the beat.",
     ["retro", "futuristic"], 252, 264, [
    frame("Cabinet", 10, 10, 232, 244, shape="rect", radius=14, fillType="linear", angle=160, fill="#ff2c2d32", fill2="#ff141417", stroke="#ff3a3b42",
          strokeWidth=1, fx={"glow": 0.45, "glowColor": "#99000000", "blur": 14, "shadowY": 6}),
    *[frame("Screw", x, y, 9, 9, shape="circle", fillType="radial", fill="#ff8d9099", fill2="#ff3a3c44", strokeType="none")
      for x, y in ((20, 20), (223, 20), (20, 235), (223, 235))],
    woofer_ring(82, "Basket", fillType="conic", fill="#ffd9dce2", fill2="#ff7d828c", fill3="#ffc3c7cf", strokeType="none", bevel=0.6, bevelSize=4),
    *bolts(76),
    woofer_ring(70, "Surround", fillType="radial", fill="#ff18181b", fill2="#ff3d3e45", strokeType="none", bevel=0.8, bevelSize=9,
                react={"source": "bass", "scale": 0.03}),
    woofer_ring(58, "Cone", fillType="radial", fill="#ff141417", fill2="#ff4a4c55", strokeType="none", react=PUMP),
    woofer_ring(46, "Ridge", fillType="none", stroke="#26ffffff", strokeWidth=1, react=PUMP),
    woofer_ring(36, "Ridge 2", fillType="none", stroke="#1fffffff", strokeWidth=1, react=PUMP),
    cover("Dust cap", WC[0] - 27, WC[1] - 27, 54, 54, shape="circle", gloss=0.45, borderWidth=2, borderColor="#ff2a2b30", transition="zoom",
          **blank("neco", "#ffff8a45", "#ff2a1206", accent="#ffffe2cc", base="#ffffb48a"), react=PUMP),
    frame("Power light", 216, 190, 8, 8, shape="circle", fillType="radial", fill="#ffffc29a", fill2=WOOF_ORANGE, strokeType="none",
          fx={"glow": 0.5, "glowColor": "#ccff7a2f", "blur": 6}, react={"source": "beat", "opacity": 0.6, "glow": 0.6}),
    frame("Badge", 26, 204, 110, 32, shape="rect", radius=4, fillType="linear", angle=90, fill="#ffbfc3ca", fill2="#ffeef0f3", fill3="#ffb3b8c0",
          strokeType="none", bevel=0.5, bevelSize=2),
    text("Title", 32, 205, 98, 17, "{title}", font=GROTESK, size=12, weight="800", color=ALU_INK, transition="fade"),
    text("Artist", 32, 221, 98, 13, "{artist}", font=GROTESK, size=9, weight="600", color="#ff5b606b", transition="fade"),
    button("Previous", 146, 209, 22, "previous", style="circle", bg="#ff2e3036", color="#ffd9dce2", iconScale=0.5, bevel=0.5),
    button("Play / pause", 172, 206, 28, "playpause", style="circle", bg=WOOF_ORANGE, color="#ff1a0d05", iconScale=0.5, bevel=0.5, press="pop"),
    button("Next", 204, 209, 22, "next", style="circle", bg="#ff2e3036", color="#ffd9dce2", iconScale=0.5, bevel=0.5),
], window={"songChange": "pulse", "clickEffect": "ring", "clickColor": "#99ff7a2f"})


# =============================================================================================
# Glossy glass (Frutiger Aero), old desktops and the old web. These lean on the materials:
# `gloss` (a sheen across the top), `bevel` (3D edges, soft or classic, raised or sunken) and
# `innerGlow`, plus glossy orb buttons, LCD digits (DSEG7) and real photos (CC0).
# =============================================================================================

AERO_SHADOW = {"glow": 0.4, "glowColor": "#8800284d", "blur": 16, "shadowY": 6}


def stripes(w, h, step=16):
    """Diagonal hazard stripes, as an SVG path (the black ones; the frame under them is yellow)."""
    d = []
    x = -h
    while x < w:
        d.append("M%g 0 H%g L%g %g H%g Z" % (x + h, x + h + step / 2, x + step / 2, h, x))
        x += step
    return " ".join(d)


# 36 ─ Aero Bubble ──────────────────────────────────────────────────────────────────────────
BLUE_LCD = "#ffbff0ff"
skin("aero-bubble", "Aero Bubble", "A glossy blue shell with a glass LCD screen and a green orb to play: pure 2000s desktop.",
     ["aero", "retro"], 388, 236, [
    frame("Rim", 10, 10, 368, 216, shape="rect", radius=58, fillType="linear", angle=180, fill="#ffeef9ff", fill2="#ffb4d6f7",
          strokeType="none", gloss=0.5, glossSize=0.3, bevel=0.5, bevelSize=5, fx=AERO_SHADOW),
    frame("Shell", 18, 18, 352, 200, shape="rect", radius=52, fillType="linear", angle=160, fill="#ff62b6f7", fill2="#ff1462c6",
          stroke="#ff0b4d9e", strokeWidth=1, gloss=0.7, glossSize=0.4, bevel=0.6, bevelSize=8, innerGlow=0.35, innerGlowColor="#cc9fe3ff"),
    frame("LCD", 34, 30, 226, 110, shape="rect", radius=22, fillType="linear", angle=180, fill="#ff0d3a6e", fill2="#ff06203d",
          strokeType="none", bevel=0.85, bevelStyle="sunken", bevelSize=6, gloss=0.16, glossSize=0.3),
    # A level meter: rows of LCD segments that light up from the left as the music gets louder
    # (low notes on the top row, high ones at the bottom), turned a quarter so the bars lie down.
    viz("Level meter", 139, -51, 16, 198, style="dots", bands=4, color="#6684e0ff", color2=BLUE_LCD, gap=0.3, roundness=0.3, rotation=90,
        pin=LEFT_MID),
    text("Label", 48, 60, 120, 13, "NOW PLAYING", font=AERO, size=9, weight="700", spacing=1.5, color="#9984d6ff"),
    text("Title", 48, 72, 198, 20, "{title}", font=AERO, size=15, weight="700", color="#ffe6f7ff"),
    text("Time ghost", 48, 94, 116, 32, "88:88", font=LCD, size=24, color="#1f84d6ff", transition="none"),
    text("Time", 48, 94, 116, 32, "{position}", font=LCD, size=24, color=BLUE_LCD, fx={"glow": 0.35, "glowColor": "#aa5fd0ff"}),
    text("Total label", 170, 96, 76, 12, "TOTAL", font=AERO, size=9, weight="700", spacing=1.5, align="right", color="#9984d6ff"),
    text("Total", 170, 108, 76, 18, "{duration}", font=LCD, size=12, align="right", color="#ff9fe0ff"),
    progress("Ring", 276, 50, 80, 80, style="ring", thickness=6, color="#ff63eb63", track="#3360f060", knob=False),
    button("Play / pause", 288, 62, 56, "playpause", style="glossy", bg="#ff3ec43e", color="#ffffffff", iconScale=0.45, press="pop"),
    progress("Progress", 34, 150, 226, 14, style="bar", thickness=6, color="#ffeef9ff", color2="#ffbde6ff", track="#4405244a", knob=True,
             knobColor="#ffffffff"),
    button("Previous", 34, 170, 28, "previous", style="glossy", bg="#ff9fd4ff", color="#ff0b4d9e", iconScale=0.5),
    button("Next", 68, 170, 28, "next", style="glossy", bg="#ff9fd4ff", color="#ff0b4d9e", iconScale=0.5),
    button("Shuffle", 108, 172, 24, "shuffle", style="plain", color="#ccffffff", activeColor="#ffbff0ff"),
    button("Like", 138, 172, 24, "like", style="plain", color="#ccffffff", activeColor="#ffff8fc7", press="bounce"),
    volume("Volume", 174, 170, 28, w=86, style="slider", direction="right", color="#ffeaf6ff", bg="#ffcfe9ff", fillColor="#ffffffff", track="#400b4d9e"),
    button("Menu", 318, 150, 24, "menu", style="glossy", bg="#ffcfe9ff", color="#ff0b4d9e", iconScale=0.55),
], window={"songChange": "shine", "clickEffect": "ring", "clickColor": "#ccffffff"})

# 37 ─ Sky Dock (a glass shelf floating in a summer sky; id "aero-glass") ─────────────────────
# The art stands on the shelf and is mirrored in its top; three glass marbles rest beside it.
AQUA = "#ff7fd3f0"
DOCK_INK = "#ff0f3550"
SKY_TEXT = {"glow": 0.5, "glowColor": "#8c0a3a66", "blur": 8, "shadowY": 1}


def shelf_top(w, h, inset):
    """The top of the glass shelf seen from a little above: a trapezoid, its back edge narrower."""
    return "M%g 0 H%g L%g %g H0 Z" % (inset, w - inset, w, h)


skin("aero-glass", "Sky Dock", "A glass shelf floating in a summer sky: the album stands on it over its own reflection, and three glass marbles play, skip back and skip ahead.",
     ["aero", "chill"], 388, 236, [
    frame("Sky", 10, 10, 368, 216, shape="rect", radius=22, fillType="image", fillImage="asset:sky", fillBlur=0, fillDim=0,
          stroke="#8cffffff", strokeWidth=1, fx={"glow": 0.45, "glowColor": "#8800284d", "blur": 18, "shadowY": 7}),
    frame("Shelf shadow", 44, 202, 300, 10, shape="circle", fillType="radial", fill="#4d0a3050", fill2="#000a3050", strokeType="none",
          fx={"glow": 0.4, "glowColor": "#400a3050", "blur": 8}),
    frame("Shelf top", 26, 160, 336, 26, shape="custom", path=shelf_top(336, 26, 14), viewBox="0 0 336 26", fillType="linear", angle=180,
          fill="#66e9f9ff", fill2="#2ec8eeff", stroke="#b3ffffff", strokeWidth=1),
    cover("Reflection", 48, 166, 108, 20, shape="rounded", radius=2, rotation=180, opacity=0.32, transition="fade",
          **blank("neco", "#ff8fd6f2", "#ff12466a", accent="#ffffffff", base="#ffb4e6f8")),
    frame("Reflection fade", 48, 166, 108, 20, shape="rect", radius=0, fillType="linear", angle=180, fill="#00c8eeff", fill2="#bfd2f2ff",
          strokeType="none"),
    frame("Shelf edge", 26, 186, 336, 14, shape="rect", radius=3, fillType="linear", angle=180, fill="#e6f4fcff", fill2="#b37fd3f0",
          stroke="#e6ffffff", strokeWidth=1, gloss=0.5, glossSize=0.45),
    progress("Progress", 40, 189, 308, 8, style="line", thickness=2, color=DOCK_INK, color2=DOCK_INK, track="#290f3550", knob=False),
    cover("Album art", 48, 56, 108, 110, shape="rounded", radius=4, gloss=0.35, borderWidth=1, borderColor="#b3ffffff",
          **blank("neco", "#ff8fd6f2", "#ff12466a", accent="#ffffffff", base="#ffb4e6f8"),
          fx={"glow": 0.35, "glowColor": "#660a3050", "blur": 10, "shadowY": 2}),
    text("Title", 182, 56, 176, 24, "{title}", font=AERO, size=18, weight="700", color="#ffffffff", fx=SKY_TEXT, transition="fade"),
    text("Artist", 182, 80, 176, 19, "{artist}", font=AERO, size=13, color="#f2ffffff", fx=SKY_TEXT, transition="fade"),
    button("Previous", 186, 134, 34, "previous", style="glossy", bg=AQUA, color=DOCK_INK, iconScale=0.42, hover="lift"),
    button("Play / pause", 228, 122, 46, "playpause", style="glossy", bg=AQUA, color=DOCK_INK, iconScale=0.42, press="pop", hover="lift",
           fx={"glow": 0.3, "glowColor": "#660a3050", "blur": 8, "shadowY": 2}),
    button("Next", 282, 134, 34, "next", style="glossy", bg=AQUA, color=DOCK_INK, iconScale=0.42, hover="lift"),
    button("Menu", 334, 26, 24, "menu", style="plain", color="#e6ffffff", iconScale=0.7, ripple=False, fx=SKY_TEXT),
], window={"chrome": "never", "songChange": "shine", "clickEffect": "glow", "clickColor": "#ccffffff"}, assets={"sky": photo("aero-sky-wide.jpg")})

# 38 ─ Sky Gadget (portrait) ────────────────────────────────────────────────────────────────
# A desktop gadget from the Aero days: the album art is the sun in its blue sky, with a soft corona
# and the song's progress running round it like the sun's path; the song and the controls are on
# a frosted strip below.
skin("sky-gadget", "Sky Gadget", "A desktop gadget from the Aero days: the album art is the sun in a blue sky, the song's progress runs round it, and the song is on frosted glass below.",
     ["aero", "cute"], 220, 264, [
    frame("Gadget", 10, 10, 200, 244, shape="rect", radius=18, fillType="image", fillImage="asset:sky", fillBlur=0, fillDim=0,
          stroke="#e6ffffff", strokeWidth=2, gloss=0.3, glossSize=0.28, bevel=0.35, bevelSize=6, fx=AERO_SHADOW),
    frame("Corona", 54, 22, 112, 112, shape="circle", fillType="radial", fill="#b3fffbe6", fill2="#00fff3c4", strokeType="none"),
    progress("Sun path", 60, 28, 100, 100, style="ring", thickness=2.5, color="#f2ffffff", track="#47ffffff", knob=False),
    cover("Album art", 70, 38, 80, 80, shape="circle", borderWidth=2, borderColor="#ccfffbe8", transition="fade", placeholder="#ffffd77a",
          placeholderImage="asset:sun",
          fx={"glow": 0.55, "glowColor": "#ccffe9a8", "blur": 16}),
    frame("Frosted strip", 22, 140, 176, 98, shape="rect", radius=12, fillType="linear", angle=180, fill="#99ffffff", fill2="#66ffffff",
          stroke="#b3ffffff", strokeWidth=1, gloss=0.35, glossSize=0.32, innerGlow=0.3),
    text("Title", 32, 152, 156, 20, "{title}", font=AERO, size=15, weight="700", align="center", color="#ff123a66"),
    text("Artist", 32, 172, 156, 16, "{artist}", font=AERO, size=11, align="center", color="#ff3a5f86"),
    button("Previous", 64, 201, 22, "previous", style="plain", color="#ff1e4f86"),
    button("Play / pause", 96, 196, 28, "playpause", style="glossy", bg="#ff2a8cf0", color="#ffffffff", iconScale=0.5),
    button("Next", 134, 201, 22, "next", style="plain", color="#ff1e4f86"),
], window={"songChange": "shine", "clickEffect": "sparkles", "clickColor": "#ffffffff"},
   assets={"sky": photo("aero-sky-tall.jpg"), "sun": svg_uri(
       '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><defs><radialGradient id="s" cx="0.42" cy="0.38" r="0.7">'
       '<stop offset="0" stop-color="#fffdf2"/><stop offset="0.6" stop-color="#ffe9a3"/><stop offset="1" stop-color="#ffc95c"/>'
       '</radialGradient></defs><rect width="100" height="100" fill="url(#s)"/></svg>')})

# 39 ─ Aero Meadow ──────────────────────────────────────────────────────────────────────────
skin("aero-meadow", "Aero Meadow", "A silver media window looking out on a green meadow, with music notes floating up.",
     ["aero", "chill"], 388, 200, [
    frame("Window", 10, 10, 368, 180, shape="rect", radius=14, fillType="linear", angle=180, fill="#ffe4ecf8", fill2="#ffb4c3da",
          stroke="#ff8494b0", strokeWidth=1, gloss=0.45, glossSize=0.16, bevel=0.3, bevelSize=4, fx=AERO_SHADOW),
    frame("Screen", 26, 26, 336, 96, shape="rect", radius=6, fillType="image", fillImage="asset:meadow", fillBlur=0, fillDim=0,
          stroke="#ff5d6f8f", strokeWidth=1, bevel=0.5, bevelStyle="sunken", bevelSize=3),
    particles("Notes", 230, 30, 120, 66, kind="notes", color="#e6ffffff", direction="up", rate=1.5, size=12, speed=16, beatBurst=True, burstCount=2),
    frame("Status bar", 26, 100, 336, 22, shape="rect", radius=6, corners=[0, 0, 6, 6], fillType="solid", fill="#d9000000", strokeType="none"),
    text("Title", 34, 102, 196, 18, "{title}", font=AERO, size=12, weight="700", color="#ffffffff"),
    text("Artist", 236, 102, 118, 18, "{artist}", font=AERO, size=12, align="right", color="#b3ffffff"),
    progress("Progress", 26, 128, 336, 10, style="bar", thickness=4, color="#ff52c452", color2="#ff3ea83e", track="#337a8aa6", knob=True,
             knobColor="#ffffffff"),
    button("Play / pause", 26, 144, 30, "playpause", style="glossy", bg="#ff2a7de0", color="#ffffffff", iconScale=0.5, press="pop"),
    button("Previous", 64, 147, 24, "previous", style="glossy", bg="#ffe4ecf8", color="#ff2a4a6a", iconScale=0.5),
    button("Next", 94, 147, 24, "next", style="glossy", bg="#ffe4ecf8", color="#ff2a4a6a", iconScale=0.5),
    button("Shuffle", 128, 148, 22, "shuffle", style="plain", color="#ff4a5a7a", activeColor="#ff2a7de0"),
    button("Like", 156, 148, 22, "like", style="plain", color="#ff4a5a7a", activeColor="#ffe8417a"),
    volume("Volume", 250, 146, 26, w=112, style="slider", direction="right", color="#ff2a4a6a", bg="#00ffffff", fillColor="#ff2a7de0", track="#337a8aa6", length=120),
], window={"songChange": "shine", "clickEffect": "glow"}, assets={"meadow": photo("meadow.jpg")})

# 40 ─ Soda Can (a lime soda standing upright; id "glossy-green") ───────────────────────────
# Brushed aluminium top and bottom, a lime body with the song printed up its side, the album art
# as the round badge, condensation on the outside, and the ring-pull plays and pauses. Fizz
# escapes from the top on the beat.
LIME, LIME_DARK = "#ff9be15d", "#ff2f5a12"
ALU = dict(fillType="linear", angle=90, fill="#ff8d949c", fill2="#fff1f3f5", fill3="#ff7c838b", strokeType="none")


def droplets(spots, color="#59ffffff"):
    """Beads of condensation: little glossy ellipses, some drawn out as they run down."""
    out = []
    for x, y, w, h in spots:
        out.append(frame("Drop", x, y, w, h, shape="circle", fillType="radial", fill=color, fill2="#1fffffff", strokeType="none", gloss=0.6,
                         glossSize=0.5))
    return out


skin("glossy-green", "Soda Can", "A lime soda can standing upright: the album art is the badge, the song runs up its side, the ring-pull plays and pauses and it fizzes on the beat.",
     ["cute", "retro"], 200, 264, [
    particles("Fizz", 56, 0, 88, 34, kind="bubbles", color="#ccffffff", direction="up", rate=2, size=5, speed=16, beatBurst=True, burstCount=4),
    frame("Can", 44, 40, 112, 202, shape="rect", radius=8, fillType="linear", angle=90, fill="#ff5c9a2c", fill2="#ffb8f07e", fill3="#ff4d8424",
          strokeType="none", fx={"glow": 0.35, "glowColor": "#73000000", "blur": 12, "shadowY": 5}),
    frame("Shine", 66, 54, 9, 174, shape="rect", radius=9999, fillType="linear", angle=90, fill="#00ffffff", fill2="#73ffffff",
          fill3="#00ffffff", strokeType="none"),
    frame("Top band", 44, 40, 112, 16, shape="rect", radius=8, corners=[8, 8, 0, 0], **ALU),
    frame("Bottom band", 44, 226, 112, 16, shape="rect", radius=8, corners=[0, 0, 8, 8], **ALU),
    frame("Bottom rim", 50, 236, 100, 14, shape="circle", fillType="linear", angle=180, fill="#ffc9ced4", fill2="#ff6f767e", strokeType="none"),
    frame("Lid", 48, 30, 104, 20, shape="circle", **ALU),
    frame("Lid well", 58, 33, 84, 13, shape="circle", fillType="linear", angle=180, fill="#ff9aa1a9", fill2="#ffdde1e5", strokeType="none"),
    button("Play / pause", 88, 22, 24, "playpause", style="outline", color="#ff5f666e", activeColor="#ff5f666e", iconScale=0.5,
           press="pop", hover="lift"),
    cover("Badge", 76, 62, 48, 48, shape="circle", borderWidth=3, borderColor="#fff7fff0", transition="spin",
          **blank("neco", "#ffd9f7b8", LIME_DARK, accent="#ff5c9a2c", base="#ffeafcd6")),
    text("Title", 42, 151, 116, 34, "{title}", font=ROUND, size=22, weight="700", color="#fffbfff5", rotation=-90,
         outline="outline", outlineColor="#cc2f5a12"),
    text("Artist", 74, 159, 116, 18, "{artist}", font=ROUND, size=12, weight="600", color=LIME_DARK, rotation=-90),
    button("Previous", 50, 130, 22, "previous", style="plain", color=LIME_DARK, iconScale=0.6),
    button("Next", 50, 196, 22, "next", style="plain", color=LIME_DARK, iconScale=0.6),
    progress("Progress", 54, 230, 92, 8, style="line", thickness=2, color="#ff3a4048", color2="#ff3a4048", track="#333a4048", knob=False),
    *droplets([(132, 70, 5, 6), (138, 92, 4, 8), (60, 124, 4, 5), (142, 150, 5, 9), (128, 200, 4, 5), (64, 214, 5, 6), (140, 118, 3, 4),
               (58, 176, 3, 4)]),
], window={"songChange": "pulse", "clickEffect": "ring", "clickColor": "#ccffffff"})

# 41 ─ Beige Box Window (a late-90s desktop program of our own; id "classic-98") ───────────────
# Beige plastic and hard bevels, built like a piece of desk hardware more than a window: a model
# plate pressed into the top edge, round beveled keys for the window, a sunken liquid-crystal
# display, a row of chunky keys with a rust-orange play key and a status bar with a resize grip.
BEIGE, BEIGE_INK, BOX_RUST, LCD_MINT = "#ffd8d0bb", "#ff2a2418", "#ffb8562e", "#ffb8f0d6"
BOX_KEY = dict(style="rounded", radius=0, bg=BEIGE, color=BEIGE_INK, bevel=1, bevelStyle="hard", press="none", hover="none", ripple=False)
BOX_ROUND = dict(BOX_KEY, radius=0.5)


def grip(s=14, step=4):
    """The ridged triangle in the bottom-right corner that says 'drag me to resize'."""
    return " ".join("M%g %g L%g %g" % (s, k, k, s) for k in range(step, s, step))


skin("classic-98", "Beige Box Window", "A late-90s desktop program in beige plastic: a model plate pressed into the top, round window keys, chunky beveled keys, a mint liquid-crystal display and a status bar. Resize it freely.",
     ["retro"], 380, 222, [
    frame("Window", 10, 10, 360, 202, shape="rect", radius=0, fillType="solid", fill=BEIGE, strokeType="none", bevel=1, bevelStyle="hard",
          bevelSize=2, fx={"glow": 0.3, "glowColor": "#73000000", "blur": 2, "shadowX": 3, "shadowY": 3}),
    # The model plate: a groove pressed into the plastic with the program's name in it.
    frame("Model plate", 26, 16, 200, 20, shape="rect", radius=0, fillType="solid", fill="#ffcbc2aa", strokeType="none", bevel=1,
          bevelStyle="hardsunken", bevelSize=1),
    frame("Plate stripe", 32, 24, 10, 4, shape="rect", radius=0, fillType="solid", fill=BOX_RUST, strokeType="none"),
    text("Caption", 48, 17, 172, 18, "Media desk MD-7", size=11, weight="700", spacing=0.4, color="#ff5a5140", outline="raised",
         outlineColor="#fff2ecdc", overflow="elide", transition="none"),
    button("Menu", 290, 16, 20, "menu", icon="more", iconScale=0.6, **BOX_ROUND),
    button("Minimize", 314, 16, 20, "collapse", icon="minus", iconScale=0.6, **BOX_ROUND),
    button("Close", 338, 16, 20, "hide", icon="close", iconScale=0.6, **dict(BOX_ROUND, color=BOX_RUST)),
    frame("Display", 26, 44, 328, 62, shape="rect", radius=0, fillType="linear", angle=180, fill="#ff0d1e1c", fill2="#ff142b27",
          strokeType="none", bevel=1, bevelStyle="hardsunken", bevelSize=2),
    text("Title", 36, 48, 308, 25, "{title}", font=PIXEL, size=20, color=LCD_MINT),
    text("Artist", 36, 74, 196, 20, "{artist}", font=PIXEL, size=16, color="#ff6fb39a"),
    text("Time ghost", 238, 74, 106, 28, "88:88", font=LCD, size=18, align="right", color="#1fb8f0d6", transition="none"),
    text("Time", 238, 74, 106, 28, "{position}", font=LCD, size=18, align="right", color=LCD_MINT),
    progress("Seek", 26, 112, 328, 16, style="segments", thickness=6, color=BOX_RUST, color2=BOX_RUST, track="#ffb3aa92", knob=False),
    button("Previous", 26, 136, 28, "previous", iconScale=0.55, **BOX_KEY),
    button("Play / pause", 58, 136, 28, "playpause", iconScale=0.55, **dict(BOX_KEY, bg=BOX_RUST, color="#fff4efe2")),
    button("Next", 90, 136, 28, "next", iconScale=0.55, **BOX_KEY),
    button("Shuffle", 128, 136, 28, "shuffle", iconScale=0.55, **dict(BOX_KEY, activeColor=BOX_RUST)),
    button("Repeat", 160, 136, 28, "repeat", iconScale=0.55, **dict(BOX_KEY, activeColor=BOX_RUST)),
    volume("Volume", 244, 136, 28, w=110, style="slider", direction="right", color=BEIGE_INK, bg=BEIGE, fillColor=BOX_RUST, track="#ff9c937c"),
    frame("Status pane", 26, 172, 120, 22, shape="rect", radius=0, fillType="solid", fill=BEIGE, strokeType="none", bevel=1,
          bevelStyle="hardsunken", bevelSize=1),
    text("Status", 32, 174, 108, 18, "{status}", size=11, color=BEIGE_INK, overflow="elide", transition="none"),
    frame("Album pane", 150, 172, 204, 22, shape="rect", radius=0, fillType="solid", fill=BEIGE, strokeType="none", bevel=1,
          bevelStyle="hardsunken", bevelSize=1),
    text("Album", 156, 174, 192, 18, "{album}", size=11, color=BEIGE_INK, overflow="elide"),
    frame("Grip", 352, 194, 14, 14, shape="custom", path=grip(), viewBox="0 0 14 14", fillType="none", stroke="#ff8a8270", strokeWidth=1.2),
], window={"chrome": "never", "songChange": "none", "clickEffect": "none"})

# 42 ─ Glossy Desk Window (an early-2000s media window of our own; id "luna") ─────────────────
# A silver-blue glossy slab with a glass tab on top holding the album's name (the window is the
# album, the playlist its songs), three round glass keys on the slab's edge, a dark screen with
# the art and a spectrum, a playlist with the song as its selected row and a row of round glass
# keys with a bigger blue one to play.
DESK_BAR = dict(fillType="linear", angle=90, fill="#ff1f5fc4", fill2="#ff3a8fe0", fill3="#ff2a9e86")
DESK_INK, DESK_SOFT, DESK_BLUE = "#ff17355e", "#ff5d7594", "#ff2f7fd8"
DESK_GLASS = dict(style="glossy", bg="#ffe9f1fa", color=DESK_INK, iconScale=0.5, ripple=False, hover="none", press="squish")
skin("luna", "Glossy Desk Window", "An early-2000s media window: a glossy silver-blue slab with a glass tab naming the album, the song as the selected row of a playlist, a dark screen with the art and round glass keys. Resize it freely.",
     ["retro", "aero"], 388, 212, [
    frame("Window", 10, 26, 368, 176, shape="rect", radius=14, fillType="linear", angle=180, fill="#fff3f7fc", fill2="#ffc9d6e6",
          stroke="#ff8ea4c0", strokeWidth=1, gloss=0.3, glossSize=0.12, fx={"glow": 0.4, "glowColor": "#73001a40", "blur": 14, "shadowY": 5}),
    frame("Tab", 22, 10, 220, 30, shape="rect", radius=11, corners=[11, 11, 0, 0], stroke="#59ffffff", strokeWidth=1, gloss=0.55,
          glossSize=0.5, **DESK_BAR, fx={"glow": 0.25, "glowColor": "#590a2a5c", "blur": 4, "shadowY": 1}),
    frame("Icon", 30, 16, 18, 18, shape="circle", fillType="radial", fill="#fff4fbff", fill2="#ff9cc8ee", stroke="#ccffffff", strokeWidth=1,
          gloss=0.5, glossSize=0.5),
    frame("Icon hole", 36, 22, 6, 6, shape="circle", fillType="solid", fill="#ff2a6fc8", strokeType="none"),
    text("Caption", 54, 15, 180, 20, "{album}", font=AERO, size=13, weight="700", color="#ffffffff", overflow="elide",
         fx={"glow": 0.4, "glowColor": "#b30a2a5c", "blur": 3, "shadowY": 1}),
    button("Minimize", 300, 32, 20, "collapse", icon="minus", **DESK_GLASS),
    button("Menu", 324, 32, 20, "menu", icon="more", **DESK_GLASS),
    button("Close", 348, 32, 20, "hide", icon="close", **dict(DESK_GLASS, color="#ffd4521f")),
    frame("Screen", 26, 58, 140, 70, shape="rect", radius=6, fillType="linear", angle=180, fill="#ff0c2340", fill2="#ff050f1f",
          strokeType="none", bevel=0.7, bevelStyle="sunken", bevelSize=3, gloss=0.1, glossSize=0.4),
    cover("Album art", 34, 65, 56, 56, shape="rounded", radius=3, gloss=0.35, borderWidth=1, borderColor="#80ffffff",
          **blank("neco", "#ff6fb0ea", "#ff0e2a52", accent="#ffffffff", base="#ff9fcff5")),
    viz("Spectrum", 98, 67, 60, 52, style="bars", bands=10, color="#ff58b4ff", color2="#ffbdeaff", gap=0.3, roundness=0.3, gain=1.1,
        addBars=False),
    frame("Playlist", 176, 58, 186, 70, shape="rect", radius=6, fillType="solid", fill="#ffffffff", stroke="#ff9fb4cc", strokeWidth=1,
          bevel=0.4, bevelStyle="sunken", bevelSize=2),
    frame("Row stripe", 180, 103, 178, 21, shape="rect", radius=4, fillType="solid", fill="#ffedf3fa", strokeType="none"),
    frame("Selected row", 180, 62, 178, 21, shape="rect", radius=4, strokeType="none", gloss=0.35, glossSize=0.5, **DESK_BAR),
    text("Title", 186, 62, 118, 21, "{title}", font=AERO, size=13, weight="700", color="#ffffffff", transition="fade"),
    text("Length", 306, 62, 46, 21, "{duration}", font=AERO, size=12, weight="700", align="right", color="#e6ffffff", transition="none"),
    text("Artist", 186, 84, 166, 19, "{artist}", font=AERO, size=12, color=DESK_INK, transition="fade"),
    text("Status", 186, 104, 166, 19, "{status}", font=AERO, size=11, color=DESK_SOFT, transition="none"),
    progress("Seek", 26, 132, 336, 16, style="bar", thickness=6, color=DESK_BLUE, color2="#ff7cc4ff", track="#ffcdd8e4", knob=True,
             knobColor="#ffffffff", knobSize=1.1),
    button("Previous", 26, 156, 26, "previous", **DESK_GLASS),
    button("Play / pause", 58, 152, 34, "playpause", **dict(DESK_GLASS, bg=DESK_BLUE, color="#ffffffff", iconScale=0.46, press="pop"),
           fx={"glow": 0.35, "glowColor": "#66103a80", "blur": 5, "shadowY": 2}),
    button("Next", 98, 156, 26, "next", **DESK_GLASS),
    text("Time", 136, 160, 64, 18, "{position}", font=AERO, size=12, weight="700", color=DESK_SOFT, transition="none"),
    button("Like", 262, 157, 24, "like", style="plain", color=DESK_SOFT, activeColor="#ffd4521f", iconScale=0.62, press="bounce"),
    volume("Volume", 292, 157, 24, w=70, style="slider", direction="right", color=DESK_INK, bg="#00ffffff", fillColor=DESK_BLUE,
           track="#ffcdd8e4"),
], window={"chrome": "never", "songChange": "shine", "clickEffect": "glow", "clickColor": "#99ffffff"})

# 43 ─ Webcore ──────────────────────────────────────────────────────────────────────────────
skin("webcore", "Webcore", "A personal homepage from the old web: twinkling night sky, scrolling title, a hit counter and an under-construction stripe.",
     ["retro", "cute"], 388, 240, [
    frame("Page", 10, 10, 368, 220, shape="rect", radius=0, fillType="linear", angle=180, fill="#ff05052e", fill2="#ff1c0240",
          stroke="#ffff3dff", strokeWidth=2, dash="dashed", dashLength=6, dashGap=4, fx={"glow": 0.35, "glowColor": "#99ff3dff"}),
    particles("Stars", 16, 16, 356, 208, kind="stars", color="#ccffffff", direction="up", rate=2, size=7, speed=5, beatBurst=True, burstCount=3),
    text("Header", 26, 26, 336, 26, "★ ~*~ NOW PLAYING ~*~ ★", font=COMIC, size=18, weight="700", align="center", color="#ffffff3a",
         anim={"type": "pulse", "speed": 0.8, "amount": 1}, transition="none"),
    frame("Construction", 26, 56, 336, 10, shape="rect", radius=0, fillType="solid", fill="#ffffd800", strokeType="none"),
    frame("Stripes", 26, 56, 336, 10, shape="custom", path=stripes(336, 10), viewBox="0 0 336 10", fillType="solid", fill="#ff111111",
          strokeType="none"),
    text("Title", 26, 72, 336, 26, "{title}", font=COMIC, size=20, weight="700", color="#ff39f3ff", transition="scramble"),
    text("Artist", 26, 98, 336, 20, "by {artist}", font=COMIC, size=14, align="center", color="#ffff7ae6"),
    cover("Album art", 30, 126, 84, 84, shape="rounded", radius=0, borderWidth=3, borderColor="#ffc0c0c0", **blank("pixel", "#ff7a2ad6", "#ffffff3a")),
    text("Visitor", 128, 126, 150, 18, "you are visitor #", font=COMIC, size=12, color="#ffffffff", transition="none"),
    frame("Counter", 128, 146, 128, 30, shape="rect", radius=0, fillType="solid", fill="#ff000000", strokeType="none", bevel=1,
          bevelStyle="hardsunken", bevelSize=2),
    text("Count ghost", 134, 149, 116, 24, "888888", font=LCD, size=16, align="right", color="#26ff3333", transition="none"),
    text("Count", 134, 149, 116, 24, "{position}", font=LCD, size=16, align="right", color="#ffff3333"),
    frame("Badge", 272, 126, 90, 31, shape="rect", radius=0, fillType="linear", angle=180, fill="#ff3a3aff", fill2="#ff10107a",
          strokeType="none", bevel=1, bevelStyle="hard", bevelSize=2),
    text("Badge text", 276, 130, 82, 23, "NECO 4EVER", font=PIXEL, size=16, align="center", color="#ffffffff", transition="none"),
    button("Previous", 128, 186, 24, "previous", style="rounded", radius=0, bg="#ffc0c0c0", color="#ff000000", bevel=1, bevelStyle="hard"),
    button("Play / pause", 156, 186, 24, "playpause", style="rounded", radius=0, bg="#ffc0c0c0", color="#ff000000", bevel=1, bevelStyle="hard"),
    button("Next", 184, 186, 24, "next", style="rounded", radius=0, bg="#ffc0c0c0", color="#ff000000", bevel=1, bevelStyle="hard"),
    button("Like", 228, 186, 24, "like", style="plain", color="#ffff7ae6", activeColor="#ffff3d8b", press="bounce"),
    text("Guestbook", 254, 188, 108, 20, "sign my guestbook", font=COMIC, size=11, color="#ffff7ae6", transition="none"),
], window={"songChange": "sparkles", "songChangeColor": "#ffffff3a", "clickEffect": "stars", "clickColor": "#ffffff3a"})

# 44 ─ LCD Deck ─────────────────────────────────────────────────────────────────────────────
AMBER = "#ffffb347"
brush = " ".join("M0 %g H368" % y for y in range(4, 144, 4))
skin("lcd-deck", "LCD Deck", "A hi-fi stereo faceplate: brushed metal, an amber LCD with segment digits and a glossy knob to play.",
     ["retro", "futuristic"], 388, 164, [
    frame("Faceplate", 10, 10, 368, 144, shape="rect", radius=12, fillType="linear", angle=180, fill="#ff3d4046", fill2="#ff1d1f22",
          fill3="#ff2c2f33", stroke="#ff55595e", strokeWidth=1, bevel=0.5, bevelSize=4, fx={"glow": 0.4, "glowColor": "#99000000", "shadowY": 5}),
    frame("Brushed", 10, 10, 368, 144, shape="custom", path=brush, viewBox="0 0 368 144", fillType="none", stroke="#0affffff", strokeWidth=1),
    frame("LCD", 26, 26, 220, 84, shape="rect", radius=6, fillType="linear", angle=180, fill="#ff1c1305", fill2="#ff0d0902", strokeType="none",
          bevel=0.8, bevelStyle="sunken", bevelSize=4, gloss=0.14, glossSize=0.3),
    text("Title", 38, 31, 196, 23, "{title}", font=PIXEL, size=18, color=AMBER, fx={"glow": 0.25, "glowColor": "#aaff9a1f"}),
    text("Artist", 38, 53, 196, 18, "{artist}", font=PIXEL, size=14, color="#ffcc8a2e"),
    text("Time ghost", 38, 72, 110, 30, "88:88", font=LCD, size=22, color="#1fffb347", transition="none"),
    text("Time", 38, 72, 110, 30, "{position}", font=LCD, size=22, color=AMBER, fx={"glow": 0.3, "glowColor": "#aaff9a1f"}),
    viz("VU", 158, 78, 76, 22, style="dots", bands=10, color=AMBER, color2="#ffff5a1f", gap=0.3, roundness=0),
    progress("Progress", 26, 122, 220, 12, style="segments", thickness=8, color=AMBER, track="#26ffb347"),
    button("Play / pause", 284, 26, 56, "playpause", style="glossy", bg="#ff4a4e55", color=AMBER, iconScale=0.42, press="spin"),
    button("Previous", 264, 98, 26, "previous", style="glossy", bg="#ff3d4046", color="#ffd9d9d9", iconScale=0.5),
    button("Next", 334, 98, 26, "next", style="glossy", bg="#ff3d4046", color="#ffd9d9d9", iconScale=0.5),
    button("Like", 300, 100, 22, "like", style="plain", color="#ff8a8f96", activeColor=AMBER),
], window={"songChange": "glitch", "songChangeStrength": 0.5, "clickEffect": "glow", "clickColor": AMBER})

# 45 ─ Lakeside (a postcard from the lake; id "lakeside") ─────────────────────────────────
# The photo on the left, the writing side on the right: the album art is the stamp, the time is
# the round postmark over it, and the song is written on the lines in pen.
PEN, POST_GREY = "#ff27467f", "#b3394a63"


def cancel_waves(w, h, n=4):
    """The wavy lines a postmark machine prints beside the date ring."""
    d = []
    for i in range(n):
        y = 4 + i * (h - 8) / (n - 1)
        d.append("M0 %.1f " % y + " ".join("Q%.1f %.1f %.1f %.1f" % (x + 5, y - 3 if (x // 10) % 2 == 0 else y + 3, x + 10, y)
                                           for x in range(0, int(w) - 9, 10)))
    return " ".join(d)


def ruled(w, ys):
    return " ".join("M0 %g H%g" % (y, w) for y in ys)


skin("lakeside", "Lakeside Postcard", "A postcard from the lake at dusk: the album art is the stamp, the time is the postmark, and the song is written on the lines in pen.",
     ["chill", "cute"], 388, 232, [
    frame("Card", 10, 10, 368, 212, shape="rect", radius=6, fillType="linear", angle=170, fill="#fff7f4ec", fill2="#ffece6d8",
          stroke="#ffdcd3c0", strokeWidth=1, fx={"glow": 0.35, "glowColor": "#66000000", "blur": 12, "shadowY": 5}),
    frame("Photo", 26, 26, 164, 180, shape="rect", radius=3, fillType="image", fillImage="asset:lake", fillBlur=0, fillDim=0,
          stroke="#33000000", strokeWidth=0.5),
    frame("Divider", 205, 34, 2, 164, shape="custom", path="M1 0 V164", viewBox="0 0 2 164", fillType="none", stroke="#40394a63",
          strokeWidth=1),
    frame("Perforations", 296, 26, 66, 78, shape="scallop", bump=5, fillType="solid", fill="#fffdfcf8", stroke="#1f000000", strokeWidth=0.5,
          fx={"glow": 0.15, "glowColor": "#33000000", "blur": 3, "shadowY": 1}),
    cover("Stamp", 303, 33, 52, 64, shape="rounded", radius=0, transition="fade",
          **blank("neco", "#ff9fc3dc", "#ff22406e", accent="#fffdfcf8", base="#ffc2dcec")),
    frame("Cancel lines", 216, 46, 56, 24, shape="custom", path=cancel_waves(56, 24), viewBox="0 0 56 24", fillType="none", stroke=POST_GREY,
          strokeWidth=1.2),
    frame("Postmark", 262, 30, 56, 56, shape="circle", fillType="none", stroke=POST_GREY, strokeWidth=1.5, rotation=-12),
    text("Postmark time", 266, 46, 48, 24, "{position}", font=MONO, size=13, weight="700", align="center", color=POST_GREY, rotation=-12,
         transition="none"),
    text("Title", 218, 104, 144, 27, "{title}", font=SCRIPT, size=17, color=PEN),
    text("Artist", 218, 134, 144, 20, "{artist}", font=COMIC, size=14, weight="700", color=PEN),
    frame("Lines", 216, 130, 146, 60, shape="custom", path=ruled(146, (1, 28, 58)), viewBox="0 0 146 60", fillType="none",
          stroke="#33394a63", strokeWidth=1),
    button("Previous", 218, 160, 24, "previous", style="plain", color=PEN, iconScale=0.6),
    button("Play / pause", 246, 158, 28, "playpause", style="outline", color=PEN, iconScale=0.5),
    button("Next", 278, 160, 24, "next", style="plain", color=PEN, iconScale=0.6),
    button("Like", 338, 160, 24, "like", style="plain", color=PEN, activeColor="#ffd8435a", iconScale=0.6, press="bounce"),
    progress("Progress", 216, 186, 146, 8, style="line", thickness=2, color=PEN, color2=PEN, track="#00000000", knob=False),
], window={"songChange": "none", "clickEffect": "none"}, assets={"lake": photo("lake-dusk.jpg")})

# =============================================================================================
# 2000s devices and the old web, and the themes that had few players
# =============================================================================================

# 47 ─ Pocket MP3 (a 2005 flash player with a cross-shaped pad) ────────────────────────────────────
MP3_INK, MP3_KEY = "#ff12304f", "#ff3a5f94"
DPAD = ("M37 0 H67 Q72 0 72 5 V32 H99 Q104 32 104 37 V67 Q104 72 99 72 H72 V99 Q72 104 67 104 H37 Q32 104 32 99 V72 H5 "
        "Q0 72 0 67 V37 Q0 32 5 32 H32 V5 Q32 0 37 0 Z")
skin("pocket-mp3", "Pocket MP3", "A candy-blue flash MP3 player from 2005: a backlit pixel screen and a cross-shaped pad, volume up and down, skipping left and right. Drag the edge to scale it.",
     ["retro", "cute"], 338, 152, [
    frame("Lanyard loop", 2, 62, 26, 28, shape="rect", radius=12, fillType="none", stroke="#ffb8c4d6", strokeWidth=4),
    frame("Body", 14, 12, 310, 128, shape="rect", radius=46, fillType="linear", angle=165, fill="#ff5aa8ff", fill2="#ff0c47c2",
          stroke="#ffcfe6ff", strokeWidth=1.5, gloss=0.6, glossSize=0.34, bevel=0.55, bevelSize=7, innerGlow=0.3, innerGlowColor="#aaa8d8ff",
          fx={"glow": 0.4, "glowColor": "#88001a4d", "blur": 14, "shadowY": 5}),
    frame("Bezel", 34, 30, 154, 92, shape="rect", radius=12, fillType="linear", angle=180, fill="#ff0b1f3d", fill2="#ff152f57",
          strokeType="none", bevel=0.7, bevelStyle="sunken", bevelSize=4),
    frame("Backlight", 40, 36, 142, 80, shape="rect", radius=6, fillType="linear", angle=180, fill="#ffd4f4ff", fill2="#ff9fd6f2",
          strokeType="none", innerGlow=0.35, innerGlowColor="#ccffffff", gloss=0.12, glossSize=0.3),
    text("Status", 46, 38, 84, 15, "{status}", font=PIXEL, size=12, color="#cc12304f", transition="none", overflow="elide"),
    text("Clock", 130, 38, 46, 15, "{time}", font=PIXEL, size=12, align="right", color="#cc12304f", transition="none", overflow="elide"),
    text("Title", 46, 52, 130, 22, "{title}", font=PIXEL, size=17, color=MP3_INK, transition="typewriter"),
    text("Artist", 46, 73, 130, 17, "{artist}", font=PIXEL, size=13, color="#dd12304f"),
    progress("Progress", 46, 95, 84, 10, style="segments", thickness=8, color=MP3_INK, track="#2612304f"),
    text("Time", 132, 92, 44, 17, "{position}", font=PIXEL, size=13, align="right", color=MP3_INK, transition="none", overflow="elide"),
    # A rubbery cross-shaped pad: up and down are the volume, left and right skip, the middle plays.
    frame("Pad", 208, 24, 104, 104, shape="custom", path=DPAD, viewBox="0 0 104 104", fillType="linear", angle=160, fill="#fffbfdff",
          fill2="#ffc4d3ea", stroke="#ff8fb3e6", strokeWidth=1, gloss=0.45, glossSize=0.4, bevel=0.45, bevelSize=4,
          fx={"glow": 0.3, "glowColor": "#66001a4d", "blur": 8, "shadowY": 2}),
    frame("Pad dimple", 240, 56, 40, 40, shape="circle", fillType="radial", fill="#ffdbe5f3", fill2="#ffb7c8e2", strokeType="none",
          bevel=0.5, bevelStyle="sunken", bevelSize=3),
    button("Volume up", 248, 28, 24, "volup", style="plain", icon="plus", color=MP3_KEY, iconScale=0.6, hover="glow"),
    button("Previous", 212, 64, 24, "previous", style="plain", color=MP3_KEY, iconScale=0.6, hover="glow"),
    button("Play / pause", 245, 61, 30, "playpause", style="glossy", bg="#ff1f6fe0", color="#ffffffff", iconScale=0.5, press="pop"),
    button("Next", 284, 64, 24, "next", style="plain", color=MP3_KEY, iconScale=0.6, hover="glow"),
    button("Volume down", 248, 100, 24, "voldown", style="plain", icon="minus", color=MP3_KEY, iconScale=0.6, hover="glow"),
], window={"songChange": "flash", "songChangeStrength": 0.5, "clickEffect": "ring", "clickColor": "#ccffffff"})

# 48 ─ Portable CD (seen from above, the album spinning as the disc) ────────────────────────
skin("cd-player", "Portable CD", "A silver portable CD player seen from above: the album spins as the disc under a smoky lid. Click the lid to pause; drag the edge to scale it.",
     ["retro"], 264, 264, [
    frame("Body", 10, 10, 244, 244, shape="rect", corners=[112, 112, 40, 40], fillType="linear", angle=160, fill="#fff6f8fb", fill2="#ffa9b2c1",
          stroke="#ff8a94a6", strokeWidth=1.5, gloss=0.3, glossSize=0.4, bevel=0.6, bevelSize=8,
          fx={"glow": 0.4, "glowColor": "#88000000", "blur": 16, "shadowY": 6}),
    frame("Brushed ring", 40, 24, 184, 184, shape="circle", fillType="conic", fill="#ffe9edf3", fill2="#ffbfc6d2", fill3="#fff8fafc",
          strokeType="none"),
    frame("Well", 48, 32, 168, 168, shape="circle", fillType="radial", fill="#ff2a2f3a", fill2="#ff0d1015", strokeType="none",
          bevel=0.6, bevelStyle="sunken", bevelSize=5),
    # A printed CD: the album art is printed on the disc, with the clear plastic ring around its
    # hole and a mirror-bright band between the two.
    cover("Disc", 56, 40, 152, 152, shape="circle", spin=True, spinSeconds=2.5, hole=True, holeSize=0.2, holeColor="#ffd9dee6",
          transition="spin", **blank("disc", "#ffd9dee6", "#ff6a7286", accent="#ff8a94a6")),
    frame("Rainbow sheen", 56, 40, 152, 152, shape="circle", fillType="conic", fill="#00ffffff", fill2="#66ff9be6", fill3="#6660e0ff", spin=3,
          strokeType="none", opacity=0.35),
    frame("Mirror band", 98, 82, 68, 68, shape="circle", fillType="conic", fill="#fff4f6fa", fill2="#ffb9c1cf", fill3="#fffcfdff", angle=30,
          stroke="#66ffffff", strokeWidth=1),
    frame("Clear hub", 106, 90, 52, 52, shape="circle", fillType="radial", fill="#d9e8edf4", fill2="#b3cdd4df", stroke="#80ffffff",
          strokeWidth=1),
    frame("Stacking ring", 113, 97, 38, 38, shape="circle", fillType="none", stroke="#59ffffff", strokeWidth=1.5),
    frame("Spindle", 120, 104, 24, 24, shape="circle", fillType="radial", fill="#fffdfdff", fill2="#ff9aa3b2", stroke="#ff7a8496", strokeWidth=1,
          gloss=0.5),
    frame("Lid", 48, 32, 168, 168, shape="circle", fillType="linear", angle=160, fill="#38ffffff", fill2="#08ffffff",
          stroke="#99ffffff", strokeWidth=1.5, gloss=0.55, glossSize=0.42, click="playpause"),
    frame("Power light", 230, 112, 8, 8, shape="circle", fillType="radial", fill="#ffb6ff9c", fill2="#ff36c25a", strokeType="none",
          fx={"glow": 0.7, "glowColor": "#cc36c25a", "blur": 6}, react={"source": "bass", "opacity": 0.5}),
    frame("Screen", 46, 210, 74, 26, shape="rect", radius=5, fillType="linear", angle=180, fill="#ff253226", fill2="#ff111a13",
          strokeType="none", bevel=0.6, bevelStyle="sunken", bevelSize=3),
    text("Time ghost", 50, 214, 66, 18, "88:88", font=LCD, size=13, align="right", color="#1f9cf0b8", transition="none"),
    text("Time", 50, 214, 66, 18, "{position}", font=LCD, size=13, align="right", color="#ff9cf0b8", transition="none",
         fx={"glow": 0.3, "glowColor": "#889cf0b8"}),
    button("Previous", 132, 211, 24, "previous", style="rounded", bg="#ffdfe4ec", color="#ff4a5568", iconScale=0.55, bevel=0.6, radius=0.4),
    button("Play / pause", 160, 208, 30, "playpause", style="rounded", bg="#ffdfe4ec", color="#ff2c3443", iconScale=0.55, bevel=0.6, radius=0.4),
    button("Next", 194, 211, 24, "next", style="rounded", bg="#ffdfe4ec", color="#ff4a5568", iconScale=0.55, bevel=0.6, radius=0.4),
], window={"songChange": "shine", "clickEffect": "ring", "clickColor": "#cc9fb3d6"})

# 49 ─ Chrome Y2K (maximalist) ─────────────────────────────────────────────────────────────
Y2K_PINK, Y2K_CYAN, Y2K_INK = "#ffff5fc8", "#ff7af0ff", "#ff40167a"
skin("chrome-y2k", "Chrome Y2K", "Maximalist 2000s: liquid chrome with a holographic border, a CD that spins, glitter, stars and a pink speech bubble.",
     ["retro", "futuristic", "cute"], 388, 236, [
    frame("Holo aura", 8, 8, 372, 220, shape="blob", liquid=True, wobble=0.45, fillType="conic", fill="#88ff8ae0", fill2="#887ae8ff",
          fill3="#88fff59a", spin=10, strokeType="none", fx={"glow": 0.5, "glowColor": "#99ff8ae0", "blur": 18}),
    frame("Chrome", 22, 24, 344, 188, shape="rect", radius=46, fillType="linear", angle=180, fill="#fffdfdff", fill2="#ff8d93a6",
          fill3="#ffe7e9f2", strokeType="conic", stroke="#ffff7ad9", stroke2="#ff7af0ff", stroke3="#fffff07a", strokeWidth=3, strokeSpin=4,
          gloss=0.8, glossSize=0.42, bevel=0.8, bevelSize=6, fx={"glow": 0.4, "glowColor": "#88401a6e", "blur": 14, "shadowY": 5}),
    frame("Holo screen", 36, 36, 316, 96, shape="rect", radius=30, fillType="conic", fill="#ffffd1f4", fill2="#ffd1f0ff", fill3="#ffeedcff",
          spin=14, strokeType="none", bevel=0.6, bevelStyle="sunken", bevelSize=5, innerGlow=0.4, innerGlowColor="#ccffffff"),
    cover("Album art", 46, 44, 80, 80, shape="circle", borderWidth=4, borderColor="#ffffffff", spin=True, spinSeconds=6, hole=True,
          holeSize=0.14, holeColor="#ffe0e3ec", gloss=0.3, **blank("disc", "#ffeef0f8", "#ff6a6f8a", accent="#ffff7ad9")),
    frame("Speech bubble", 140, 42, 124, 30, shape="bubble", radius=13, bump=7, fillType="linear", angle=180, fill="#ffff7fd4", fill2=Y2K_PINK,
          stroke="#ffffffff", strokeWidth=2, gloss=0.5, glossSize=0.45),
    text("Now playing", 146, 42, 112, 23, "now playing!", font=SCRIPT, size=13, align="center", color="#ffffffff", transition="none",
         fx={"glow": 0.4, "glowColor": "#99b0207a", "blur": 4}),
    text("Title", 140, 76, 132, 22, "{title}", font=TECH, size=15, weight="800", color=Y2K_INK, outline="raised", outlineColor="#ccffffff",
         transition="wave"),
    text("Artist", 140, 98, 132, 18, "{artist}", font=ROUND, size=13, weight="500", color="#ff8a3fb8"),
    viz("Spectrum", 282, 48, 58, 74, style="bars", bands=8, color=Y2K_PINK, color2=Y2K_CYAN, gap=0.3, roundness=1),
    progress("Progress", 42, 138, 304, 16, style="bar", thickness=6, color=Y2K_PINK, color2=Y2K_CYAN, track="#33402060", knob=True,
             knobColor="#ffffffff", knobSize=1.2),
    button("Like", 46, 162, 26, "like", style="plain", color=Y2K_INK, activeColor=Y2K_PINK, press="bounce"),
    button("Shuffle", 78, 163, 24, "shuffle", style="plain", color="#cc40167a", activeColor=Y2K_PINK),
    button("Previous", 132, 160, 32, "previous", style="glossy", bg="#ffc9d0e0", color=Y2K_INK, iconScale=0.5),
    button("Play / pause", 170, 156, 40, "playpause", style="glossy", bg=Y2K_PINK, color="#ffffffff", iconScale=0.48, press="jelly",
           fx={"glow": 0.4, "glowColor": "#99ff5fc8", "blur": 10}),
    button("Next", 216, 160, 32, "next", style="glossy", bg="#ffc9d0e0", color=Y2K_INK, iconScale=0.5),
    # (a speaker that pops up its slider: rising bars here would only repeat the spectrum above)
    volume("Volume", 316, 163, 26, style="bubble", direction="up", color=Y2K_INK, bg="#33ffffff", fillColor=Y2K_PINK, track="#33402060",
           length=110),
    particles("Glitter", 24, 26, 340, 184, kind="sparkle", color="#ffffffff", direction="up", rate=3, size=9, speed=10, beatBurst=True, burstCount=3),
    sticker("Big star", 112, 28, 22, 22, "builtin:star", color="#ffffe45c", anim={"type": "pulse", "speed": 0.8, "amount": 1.2},
            fx={"glow": 0.5, "glowColor": "#ccffd23d", "blur": 6}),
    sticker("Sparkle", 336, 26, 20, 20, "builtin:sparkle", color="#ffffffff", anim={"type": "spin", "speed": 0.3}),
    sticker("Little star", 30, 120, 14, 14, "builtin:star", color=Y2K_CYAN, anim={"type": "blink", "speed": 0.6, "amount": 1}),
], window={"songChange": "sparkles", "clickEffect": "stars", "clickColor": Y2K_PINK})

# 50 ─ Car Stereo (a 2000s head unit; id "glossy-blue") ────────────────────────────────────
# Gloss black faceplate, a CD slot, an ice-blue dot-matrix display, a big volume knob and six
# numbered preset keys that play, skip, shuffle, repeat and like.
ICE, ICE_DIM = "#ff6fd3ff", "#ff3a7c99"
ICE_GLOW = {"glow": 0.45, "glowColor": "#aa2fa8ff", "blur": 6}
PRESET = dict(style="rounded", radius=0.22, bg="#ff1e2128", color="#ffc4ccd6", activeColor=ICE, gloss=0.4, bevel=0.35, iconScale=0.5,
              press="squish", hover="glow", ripple=False)
PRESETS = [("Previous", "previous"), ("Play / pause", "playpause"), ("Next", "next"), ("Shuffle", "shuffle"), ("Repeat", "repeat"),
           ("Like", "like")]


def preset_row(x0, x1, y, s=28, label_h=12):
    """Six square keys spread from x0 to x1, each with its number printed above it."""
    gap = (x1 - x0 - s * len(PRESETS)) / (len(PRESETS) - 1)
    out = []
    for i, (name, action) in enumerate(PRESETS):
        x = x0 + i * (s + gap)
        out.append(text("Preset number", x, y - label_h - 1, s, label_h, str(i + 1), font=AERO, size=9, weight="700", align="center",
                        color="#ff7d8794", transition="none"))
        out.append(button(name, x, y, s, action, **PRESET))
    return out


skin("glossy-blue", "Car Stereo", "A 2000s car stereo: gloss black, an ice-blue dot-matrix display, a big volume knob and six numbered preset keys.",
     ["retro"], 388, 160, [
    frame("Faceplate", 10, 10, 368, 140, shape="rect", radius=14, fillType="linear", angle=180, fill="#ff2e3139", fill2="#ff0a0b0e",
          fill3="#ff15171b", stroke="#ff3e434c", strokeWidth=1, gloss=0.3, glossSize=0.3,
          fx={"glow": 0.4, "glowColor": "#99000000", "blur": 14, "shadowY": 5}),
    frame("CD slot", 130, 20, 220, 4, shape="rect", radius=2, fillType="solid", fill="#ff000000", stroke="#26ffffff", strokeWidth=0.5),
    volume("Volume", 28, 42, 76, style="knob", color="#ffd7dde4", bg="#ff22252c", fillColor=ICE, track="#33ffffff"),
    frame("Display", 120, 28, 242, 60, shape="rect", radius=5, fillType="linear", angle=180, fill="#ff02121b", fill2="#ff052231",
          strokeType="none", bevel=0.8, bevelStyle="sunken", bevelSize=3, gloss=0.12, glossSize=0.35),
    text("Title", 130, 31, 222, 30, "{title}", font=PIXEL, size=24, color=ICE, fx=ICE_GLOW, transition="scramble"),
    text("Artist", 130, 60, 156, 24, "{artist}", font=PIXEL, size=18, color=ICE_DIM, overflow="elide"),
    text("Time", 288, 60, 64, 24, "{position}", font=PIXEL, size=18, align="right", color=ICE, fx=ICE_GLOW, transition="none"),
    *preset_row(120, 362, 106),
], window={"songChange": "flash", "songChangeColor": ICE, "songChangeStrength": 0.4, "clickEffect": "glow", "clickColor": "#996fd3ff"})

# 51 ─ Highway Exit (an overhead exit sign at night; id "night-drive") ──────────────────────
# The song is the destination, the artist the town after it, the exit number is the song's length
# and the distance left is the time left. The arrow takes the exit (next song); under the sign
# the lane dashes run and the shoulder line fills in as the song goes.
EXIT_GREEN, EXIT_WHITE = "#ff0b6e3a", "#fffdfdf8"
EXIT_ARROW = '<svg xmlns="http://www.w3.org/2000/svg" width="192" height="192" viewBox="0 0 48 48"><path transform="rotate(45 24 24)" d="M24 3 L41 21 H30.5 V45 H17.5 V21 H7 Z" fill="#fdfdf8"/></svg>'
skin("night-drive", "Highway Exit", "An exit sign over the highway at night: the song is the destination, its length the exit number and the time left the distance. The arrow takes the exit to the next song.",
     ["chill", "retro"], 388, 208, [
    frame("Night", 10, 10, 368, 188, shape="rect", radius=20, fillType="linear", angle=180, fill="#ff070b17", fill2="#ff141c30", strokeType="none",
          fx={"glow": 0.4, "glowColor": "#99000000", "blur": 14, "shadowY": 5}),
    frame("Gantry", 10, 64, 368, 8, shape="custom", path="M0 1 H368 M0 7 H368 " + " ".join("M%d 1 L%d 7" % (x, x + 6) for x in range(0, 362, 12)),
          viewBox="0 0 368 8", fillType="none", stroke="#ff3b4252", strokeWidth=1.2),
    frame("Tab", 254, 28, 94, 27, shape="rect", radius=6, corners=[6, 6, 0, 0], fillType="solid", fill=EXIT_GREEN, stroke=EXIT_WHITE,
          strokeWidth=2),
    text("Exit number", 258, 30, 86, 22, "EXIT {duration}", font=GROTESK, size=13, weight="800", align="center", color=EXIT_WHITE,
         transition="none"),
    frame("Sign", 26, 50, 336, 106, shape="rect", radius=10, fillType="linear", angle=180, fill="#ff0e7a42", fill2="#ff0a6233",
          strokeType="none", fx={"glow": 0.35, "glowColor": "#80000000", "blur": 10, "shadowY": 4}),
    frame("Border", 30, 54, 328, 98, shape="rect", radius=7, fillType="none", stroke=EXIT_WHITE, strokeWidth=2.5),
    text("Title", 46, 63, 232, 30, "{title}", font=GROTESK, size=22, weight="700", color=EXIT_WHITE, transition="slideleft"),
    text("Artist", 46, 93, 232, 20, "{artist}", font=GROTESK, size=14, weight="600", color="#ffd4ecdc", transition="slideleft"),
    button("Previous", 44, 121, 24, "previous", style="plain", color=EXIT_WHITE, iconScale=0.6),
    button("Play / pause", 72, 119, 28, "playpause", style="outline", color=EXIT_WHITE, iconScale=0.5),
    text("Distance", 110, 122, 90, 22, "{remaining}", font=GROTESK, size=14, weight="700", color=EXIT_WHITE, transition="none"),
    button("Next", 288, 75, 56, "next", image="asset:exit-arrow", style="plain", iconScale=0.82, hover="lift", press="squish"),
    frame("Road", 10, 160, 368, 38, shape="rect", radius=20, corners=[0, 0, 20, 20], fillType="linear", angle=180, fill="#ff22252d",
          fill2="#ff15171d", strokeType="none"),
    progress("Shoulder line", 26, 160, 336, 8, style="line", thickness=2, color="#fff2c230", color2="#fff2c230", track="#26f2c230", knob=False),
    frame("Lane dashes", 26, 178, 336, 4, shape="custom", path="M0 2 H336", viewBox="0 0 336 4", fillType="none", stroke="#d9fdfdf8",
          strokeWidth=3, dash="dashed", dashLength=5, dashGap=4, dashSpeed=1.5, react={"source": "beat", "opacity": 0.35}),
], window={"songChange": "none", "clickEffect": "ring", "clickColor": "#99fdfdf8"},
     assets={"exit-arrow": svg_uri(EXIT_ARROW)})

# 52 ─ Neon Alley (a street of neon signs) ─────────────────────────────────────────────────
# A street of neon signs on a warm night, and one more sign hung among them: the song, in a pink
# script tube on a dark board slung from two wires, the artist on a small cyan sign under it.
NA_PINK, NA_CYAN = "#ffff3d8f", "#ff7af7ff"
NA_WIRE = dict(shape="rect", radius=1, fillType="solid", fill="#cc0a0608", strokeType="none")
skin("neon-alley", "Neon Alley", "A street of neon signs on a warm night, and the song hung among them as one more sign, glowing pink.",
     ["chill", "retro"], 320, 236, [
    frame("Street", 10, 10, 300, 216, shape="rect", radius=20, fillType="image", fillImage="asset:alley", fillBlur=0, fillDim=0.18,
          stroke="#55ff4f9a", strokeWidth=1, fx={"glow": 0.4, "glowColor": "#77ff3d8f", "blur": 16, "shadowY": 4}),
    frame("Night", 10, 10, 300, 216, shape="rect", radius=20, fillType="linear", angle=180, fill="#00080410", fill2="#59080410",
          fill3="#f2080410", strokeType="none"),
    frame("Left wire", 56, 10, 2, 74, **NA_WIRE),
    frame("Right wire", 262, 10, 2, 74, **NA_WIRE),
    frame("Sign board", 30, 82, 260, 56, shape="rect", radius=10, fillType="solid", fill="#e6120810", stroke="#ff2a1420", strokeWidth=2,
          fx={"glow": 0.4, "glowColor": "#99000000", "blur": 10, "shadowY": 3}),
    frame("Sign tube", 36, 88, 248, 44, shape="rect", radius=7, fillType="none", stroke=NA_PINK, strokeWidth=2,
          fx={"glow": 0.6, "glowColor": "#ddff3d8f", "blur": 8}, anim={"type": "breathe", "speed": 0.3, "amount": 0.1}),
    text("Title", 46, 91, 228, 38, "{title}", font=SCRIPT, size=20, align="center", color="#fffff0f6", transition="blur",
         fx={"glow": 0.7, "glowColor": "#eeff3d8f", "blur": 10}),
    frame("Small sign", 84, 144, 152, 24, shape="rect", radius=6, fillType="solid", fill="#e6120810", stroke="#cc7af7ff", strokeWidth=1.5,
          fx={"glow": 0.45, "glowColor": "#aa00e5ff", "blur": 8}),
    text("Artist", 90, 147, 140, 18, "{artist}", font=SOFT, size=12, weight="700", align="center", color=NA_CYAN, transition="fade",
         fx={"glow": 0.5, "glowColor": "#cc00e5ff", "blur": 6}),
    progress("Progress", 26, 188, 150, 10, style="glow", thickness=3, color=NA_PINK, color2=NA_CYAN, track="#26ffffff", knob=False),
    button("Previous", 198, 182, 24, "previous", style="plain", color="#fffff0f6", hover="glow"),
    button("Play / pause", 228, 178, 32, "playpause", style="circle", bg=NA_PINK, color="#ffffffff", iconScale=0.5,
           fx={"glow": 0.5, "glowColor": "#ccff3d8f", "blur": 8}),
    button("Next", 266, 182, 24, "next", style="plain", color="#fffff0f6", hover="glow"),
], window={"songChange": "flicker", "songChangeStrength": 0.7, "clickEffect": "glow", "clickColor": "#ccff3d8f"},
   assets={"alley": photo("neon-street.jpg")})

# 53 ─ Swiss (a poster grid) ───────────────────────────────────────────────────────────────
# A two-column poster: the art and, under it, the time played set huge in heavy grotesque as the
# poster's one big element; the song, the bar and the controls in the right column. Cool white
# paper and cobalt ink instead of the cream-and-red everyone reaches for: the blue of offset
# printing, crisp against a cold sheet, with true black for the type.
SW_PAPER, SW_COBALT, SW_INK = "#fff1f4f8", "#ff1c3fd1", "#ff000000"
skin("swiss", "Swiss", "A poster grid: cool white paper, cobalt ink, the time played set huge and nothing else. Resize it freely.",
     ["minimal"], 388, 204, [
    frame("Paper", 10, 10, 368, 184, shape="rect", radius=3, fillType="solid", fill=SW_PAPER, stroke="#14000000", strokeWidth=1,
          fx={"glow": 0.25, "glowColor": "#4d0a1a40", "blur": 12, "shadowY": 4}),
    cover("Album art", 26, 26, 96, 96, shape="rounded", radius=0, **blank("poster", "#ffd9dfe8", SW_INK, accent=SW_COBALT)),
    text("Time", 26, 122, 100, 55, "{position}", font=GROTESK, size=44, weight="800", spacing=-1.5, color=SW_COBALT, overflow="shrink",
         transition="none"),
    text("Title", 138, 26, 224, 32, "{title}", font=GROTESK, size=25, weight="800", spacing=-0.5, color=SW_INK, transition="slideleft"),
    text("Artist", 138, 58, 224, 18, "{artist}", font=GROTESK, size=13, weight="500", color="#a6000000", transition="slideleft"),
    progress("Progress", 138, 110, 224, 10, style="line", thickness=2, color=SW_INK, color2=SW_INK, track="#1f000000", knob=True,
             knobColor=SW_COBALT, knobSize=0.9),
    text("Length", 302, 122, 60, 15, "{duration}", font=GROTESK, size=10, weight="700", align="right", color="#8c000000", transition="none",
         overflow="elide"),
    button("Previous", 138, 153, 22, "previous", style="plain", color=SW_INK),
    button("Play / pause", 166, 150, 28, "playpause", style="rounded", radius=0, bg=SW_COBALT, color=SW_PAPER, iconScale=0.5),
    button("Next", 200, 153, 22, "next", style="plain", color=SW_INK),
    volume("Volume", 256, 153, 22, w=70, style="slider", direction="right", color=SW_INK, fillColor=SW_COBALT, track="#1f000000"),
    button("Like", 340, 153, 22, "like", style="plain", color=SW_INK, activeColor=SW_COBALT),
], window={"songChange": "none", "clickEffect": "none"})

# 54 ─ Glitter Profile (the song on a 2000s profile page) ──────────────────────────────────
GP_PINK, GP_LILAC = "#ffff3dbb", "#ffb14dff"
skin("glitter-profile", "Glitter Profile", "The song on a 2000s profile page: glitter, a heart, marching dots, stars and a big ~*~ header. Drag the edge to scale it.",
     ["retro", "cute"], 360, 198, [
    frame("Page", 10, 10, 340, 178, shape="rect", radius=14, fillType="linear", angle=160, fill="#ff1a0313", fill2="#ff320826",
          strokeType="conic", stroke=GP_PINK, stroke2="#ffffffff", stroke3=GP_LILAC, strokeWidth=3, strokeSpin=3, dash="dotted",
          dashSpeed=2, dashGap=3, fx={"glow": 0.5, "glowColor": "#99ff3dbb", "blur": 14}),
    particles("Glitter", 14, 14, 332, 170, kind="sparkle", color="#ffffc6f0", direction="up", rate=5, size=8, speed=8, beatBurst=True, burstCount=4),
    text("Header", 26, 26, 308, 21, "~*~ my profile song ~*~", font=COMIC, size=15, weight="700", align="center", color="#ffff9ae6",
         transition="none", fx={"glow": 0.6, "glowColor": "#ccff3dbb", "blur": 6}, anim={"type": "breathe", "speed": 0.6, "amount": 0.4}),
    frame("Heart", 22, 50, 124, 118, shape="heart", fillType="linear", angle=150, fill=GP_PINK, fill2=GP_LILAC, stroke="#ffffffff", strokeWidth=2,
          fx={"glow": 0.5, "glowColor": "#aaff3dbb", "blur": 10}, react={"source": "bass", "scale": 0.06}),
    cover("Album art", 47, 64, 74, 74, shape="circle", borderWidth=3, borderColor="#ffffffff", react={"source": "bass", "scale": 0.06},
          **blank("sparkle", "#ff7a1a5c", "#ffff9ae6", accent="#ffffd23d")),
    sticker("Crown", 70, 36, 28, 22, "builtin:crown", color="#ffffd23d", rotation=-12, fx={"glow": 0.5, "glowColor": "#ccffd23d", "blur": 6}),
    text("Title", 160, 54, 174, 22, "{title}", font=COMIC, size=16, weight="700", color="#ffffffff", outline="outline", outlineColor="#ffd0207f"),
    text("Artist", 160, 78, 174, 17, "{artist}", font=COMIC, size=12, color="#ffffb8ec"),
    text("Time", 160, 98, 174, 15, "{position} / {duration}", font=COMIC, size=10, color="#ccffffff", transition="none"),
    progress("Progress", 160, 118, 174, 10, style="dots", thickness=7, color=GP_PINK, track="#40ffffff"),
    button("Previous", 160, 138, 26, "previous", style="rounded", bg="#ff4a0f3c", color="#ffff9ae6", bevel=0.5, gloss=0.4, iconScale=0.5),
    button("Play / pause", 190, 136, 30, "playpause", style="rounded", bg=GP_PINK, color="#ffffffff", bevel=0.5, gloss=0.5, iconScale=0.5,
           press="jelly"),
    button("Next", 224, 138, 26, "next", style="rounded", bg="#ff4a0f3c", color="#ffff9ae6", bevel=0.5, gloss=0.4, iconScale=0.5),
    button("Like", 262, 139, 24, "like", style="plain", color="#ffff9ae6", activeColor=GP_PINK, press="bounce"),
    volume("Volume", 296, 139, 22, w=38, style="bars", steps=5, barRadius=2, fillColor=GP_PINK, track="#40ffffff"),
    sticker("Star", 318, 158, 18, 18, "builtin:star", color="#ffffe45c", anim={"type": "spin", "speed": 0.4}),
    sticker("Sparkle", 156, 162, 16, 16, "builtin:sparkle", color="#ffffffff", anim={"type": "blink", "speed": 0.8, "amount": 1}),
], window={"songChange": "hearts", "clickEffect": "hearts", "clickColor": GP_PINK})

# 55 ─ School Binder (a see-through blue ring binder from the mid-2000s) ──────────────────────
# Frosted blue plastic with the silver rings showing through at the spine, the album art stuck on
# as a sticker, the song handwritten on the insert card in its clear pocket, stickers everywhere
# and a clear plastic ruler along the bottom that a pink pen marks as the song plays.
BINDER_BLUE, PEN_BLUE, GEL_PINK = "#ff4f9fe6", "#ff1f3f9a", "#ffff5fa2"


def ruler_ticks(w, h, step=6):
    """The marks along the top of a ruler: a long one every five."""
    return " ".join("M%g 0 V%g" % (x, h if i % 5 == 0 else h * 0.55) for i, x in enumerate(range(3, int(w) - 2, step)))


skin("school-binder", "School Binder", "A see-through blue ring binder from the mid-2000s: the album art is a sticker, the song is handwritten on the insert card, stickers all over and a ruler that a pink pen marks as the song plays.",
     ["cute", "retro"], 388, 240, [
    frame("Cover", 10, 10, 368, 220, shape="rect", radius=12, fillType="linear", angle=150, fill="#f27dbaf0", fill2="#f2468fdc", stroke="#ccb8deff",
          strokeWidth=1.5, gloss=0.22, glossSize=0.35, innerGlow=0.3, innerGlowColor="#80d8eeff",
          fx={"glow": 0.35, "glowColor": "#661a3a66", "blur": 14, "shadowY": 5}),
    frame("Spine", 10, 10, 36, 220, shape="rect", radius=12, corners=[12, 0, 0, 12], fillType="linear", angle=90, fill="#cc2f73c4",
          fill2="#992f73c4", strokeType="none"),
    frame("Crease", 45, 14, 2, 212, shape="rect", radius=1, fillType="solid", fill="#66d8eeff", strokeType="none"),
    *[frame("Ring", 20, y, 24, 30, shape="circle", fillType="none", stroke="#ffe9eef5", strokeWidth=4, opacity=0.55) for y in (40, 105, 170)],
    frame("Insert card", 170, 28, 192, 104, shape="rect", radius=3, fillType="solid", fill="#fffdfdfb", strokeType="none", rotation=1,
          fx={"glow": 0.25, "glowColor": "#4d0a2a5c", "blur": 6, "shadowY": 2}),
    frame("Card lines", 170, 28, 192, 104, shape="custom", path="M0 34 H192 M0 60 H192 M0 84 H192", viewBox="0 0 192 104",
          fillType="none", stroke="#59559de0", strokeWidth=1, rotation=1),
    frame("Margin", 170, 28, 192, 104, shape="custom", path="M20 0 V104", viewBox="0 0 192 104", fillType="none", stroke="#80ff5f7a",
          strokeWidth=1, rotation=1),
    text("Title", 196, 30, 158, 30, "{title}", font=SCRIPT, size=17, color=PEN_BLUE, rotation=1, transition="typewriter"),
    text("Artist", 196, 66, 158, 20, "{artist}", font=COMIC, size=13, weight="700", color="#ff3558c4", rotation=1, transition="typewriter"),
    text("Album", 196, 90, 158, 18, "{album}", font=COMIC, size=11, weight="700", color="#ff6b86c9", rotation=1, transition="typewriter"),
    cover("Sticker", 66, 40, 88, 88, shape="rounded", radius=8, borderWidth=4, borderColor="#ffffffff", rotation=-6, transition="flip",
          **blank("neco", "#ffffd3e4", "#ff7a2347", accent=GEL_PINK, base="#ffffe6ef"),
          fx={"glow": 0.3, "glowColor": "#590a2a5c", "blur": 5, "shadowY": 2}),
    sticker("Star", 136, 112, 28, 28, "builtin:star", color="#ffffd93d", rotation=12, fx={"glow": 0.2, "glowColor": "#66000000", "blur": 3, "shadowY": 1}),
    sticker("Heart", 62, 138, 24, 24, "builtin:heart", color=GEL_PINK, rotation=-10, fx={"glow": 0.2, "glowColor": "#66000000", "blur": 3, "shadowY": 1}),
    sticker("Little star", 338, 140, 18, 18, "builtin:star", color="#ffb8f0ff", rotation=-14),
    sticker("Sparkle", 98, 150, 16, 16, "builtin:sparkle", color="#ffffffff", anim={"type": "breathe", "speed": 0.5, "amount": 0.6}),
    button("Previous", 196, 144, 28, "previous", style="circle", bg="#ffffffff", color=PEN_BLUE, iconScale=0.5,
           fx={"glow": 0.25, "glowColor": "#4d0a2a5c", "blur": 3, "shadowY": 1}),
    button("Play / pause", 230, 140, 36, "playpause", style="circle", bg=GEL_PINK, color="#ffffffff", iconScale=0.5, press="bounce",
           fx={"glow": 0.25, "glowColor": "#4d0a2a5c", "blur": 3, "shadowY": 1}),
    button("Next", 272, 144, 28, "next", style="circle", bg="#ffffffff", color=PEN_BLUE, iconScale=0.5,
           fx={"glow": 0.25, "glowColor": "#4d0a2a5c", "blur": 3, "shadowY": 1}),
    button("Like", 306, 144, 28, "like", style="plain", color="#ffffffff", activeColor=GEL_PINK, iconScale=0.6, press="bounce"),
    frame("Ruler", 62, 186, 300, 28, shape="rect", radius=3, fillType="linear", angle=180, fill="#8cf4fbff", fill2="#59f4fbff",
          stroke="#e6ffffff", strokeWidth=1, gloss=0.3, glossSize=0.4),
    frame("Ruler marks", 62, 187, 300, 10, shape="custom", path=ruler_ticks(300, 10), viewBox="0 0 300 10", fillType="none",
          stroke="#b31f3f9a", strokeWidth=1),
    progress("Progress", 68, 200, 288, 10, style="bar", thickness=5, color="#d9ff5fa2", color2="#d9ff8fc0", track="#00000000", knob=False),
], window={"songChange": "pop", "songChangeStrength": 0.6, "clickEffect": "stars", "clickColor": "#ffffd93d"})


# =============================================================================================
# Players that sing along: the lyrics are the point, each in a place where words belong.
# =============================================================================================

# Karaoke TV (a small CRT on the karaoke stand) ───────────────────────────────────────────────
# Stock footage of the sea at dusk, and the lyrics along the bottom of the picture the way a
# karaoke machine sets them: white letters with a thick blue edge, filling in yellow as they are
# sung, the next line waiting under the one being sung. The song's name opens each song like a
# title card and goes away. The side panel is the set's own: speaker slots, a red LED counter,
# channel up and down (next and previous) and the power key (play / pause).
KTV_BLUE, KTV_YELLOW, KTV_WHITE = "#ff1638a8", "#ffffe600", "#fffdfdff"
KTV_EDGE = {"glow": 1, "glowColor": KTV_BLUE, "blur": 3, "spread": 0.7}
KTV_KEY = dict(style="rounded", radius=0.3, bg="#ff2b2c31", color="#ffc9ccd4", iconScale=0.5, bevel=0.5, hover="none", ripple=False)


def slots(w, h, step=6):
    """Speaker slots: short horizontal grooves, rounded at their ends."""
    return " ".join("M2 %g H%g" % (y, w - 2) for y in range(2, int(h) - 1, step))


skin("karaoke-tv", "Karaoke TV", "A little karaoke TV: the lyrics run along the bottom of the picture in white with a thick blue edge and fill in yellow as they are sung, the song's name opens each song like a title card, and the side keys change the channel. Turn lyrics on in Settings → Music.",
     ["retro", "lyrics"], 390, 256, [
    frame("Cabinet", 10, 10, 370, 236, shape="rect", radius=22, fillType="linear", angle=180, fill="#ff3a3b41", fill2="#ff1f2024",
          stroke="#ff0e0e10", strokeWidth=1, bevel=0.35, bevelSize=4, fx={"glow": 0.45, "glowColor": "#99000000", "blur": 14, "shadowY": 6}),
    frame("Bezel", 22, 22, 282, 212, shape="rect", radius=16, fillType="linear", angle=180, fill="#ff121316", fill2="#ff1b1c20",
          strokeType="none", bevel=0.5, bevelStyle="sunken", bevelSize=3),
    frame("Screen", 30, 30, 266, 196, shape="rect", radius=11, fillType="image", fillImage="asset:sea", fillBlur=0, fillDim=0.12,
          strokeType="none", gloss=0.16, glossSize=0.32),
    frame("Scan lines", 30, 30, 266, 196, shape="custom", path=" ".join("M0 %g H266" % y for y in range(1, 196, 3)), viewBox="0 0 266 196",
          fillType="none", stroke="#1f000000", strokeWidth=1),
    # The title card: the song's name over the picture for a moment when it starts.
    text("Song name", 46, 44, 234, 28, "{title}", font=GROTESK, size=20, weight="900", color=KTV_WHITE, outline="outline",
         outlineColor=KTV_BLUE, fx=KTV_EDGE, show="songchange", transition="fade"),
    text("Singer", 46, 72, 234, 22, "{artist}", font=GROTESK, size=14, weight="700", color=KTV_YELLOW, outline="outline",
         outlineColor=KTV_BLUE, fx=KTV_EDGE, show="songchange", transition="fade"),
    # Every line in the same size: a long one goes on over the next row (room for two lines of two).
    lyrics("Lyrics", 46, 116, 234, 100, linesBefore=0, linesAfter=1, font=GROTESK, size=19, weight="900", color=KTV_WHITE,
           otherColor=KTV_WHITE, otherScale=1, align="left", overflow="wrap", lineSpacing=0.3, focus="upper", fadeEdges=False,
           distanceDim=0, highlight="auto", karaokeColor=KTV_YELLOW, sweepSoftness=0.12, scrollTime=320, stagger=False,
           gapIndicator="dots", outline="outline", outlineColor=KTV_BLUE, fx=KTV_EDGE),
    frame("Speaker", 318, 30, 46, 64, shape="custom", path=slots(46, 64), viewBox="0 0 46 64", fillType="none", stroke="#ff0c0c0e",
          strokeWidth=2.5),
    frame("Counter window", 318, 104, 46, 22, shape="rect", radius=4, fillType="solid", fill="#ff160707", strokeType="none",
          bevel=0.6, bevelStyle="sunken", bevelSize=2),
    text("Counter", 318, 104, 46, 22, "{position}", font=LCD, size=10, align="center", color="#ffff3b30",
         fx={"glow": 0.5, "glowColor": "#ccff2a1a", "blur": 4}, transition="none"),
    button("Channel up", 327, 134, 28, "next", icon="next", **KTV_KEY),
    button("Channel down", 327, 166, 28, "previous", icon="previous", **KTV_KEY),
    button("Power key", 325, 198, 32, "playpause", style="circle", bg="#ff2b2c31", color="#ffc9ccd4", iconScale=0.46, bevel=0.6,
           hover="none", ripple=False),
], window={"songChange": "glitch", "songChangeStrength": 0.45, "clickEffect": "none"}, assets={"sea": photo("ocean-dusk.jpg")})

SCALE_LATER.append("karaoke-tv")  # an object: it grows and shrinks as a whole

# Subtitle Strip (no box at all, for the bottom of the screen; resizes freely) ──────────────────
# The line being sung as a film subtitle: white with a black edge, fading from one line to the
# next, a long line going on over a second row. A music cue in the corner names the song when it
# changes, the way subtitles say what is playing; the controls come with the mouse.
SUB_EDGE = {"glow": 0.85, "glowColor": "#e6000000", "blur": 3, "spread": 0.55}
skin("subtitle-strip", "Subtitle Strip", "The lyrics as film subtitles at the bottom of your screen: white with a black edge, one line at a time, a note in the corner naming the song when it changes. Controls come with the mouse; drag the edge to widen it. Turn lyrics on in Settings → Music.",
     ["minimal", "lyrics"], 390, 100, [
    text("Music cue", 14, 6, 196, 20, "♪ {title}", size=13, italic=True, color="#f2ffffff", outline="outline", outlineColor="#ff000000",
         fx=SUB_EDGE, show="songchange", transition="fade", pin={"h": "left", "v": "top"}),
    button("Previous", 304, 6, 22, "previous", style="plain", color="#ffffffff", iconScale=0.7, fx=SHADOW, show="hover", pin={"h": "right", "v": "top"}),
    button("Play / pause", 328, 4, 26, "playpause", style="plain", color="#ffffffff", iconScale=0.75, fx=SHADOW, show="hover", pin={"h": "right", "v": "top"}),
    button("Next", 356, 6, 22, "next", style="plain", color="#ffffffff", iconScale=0.7, fx=SHADOW, show="hover", pin={"h": "right", "v": "top"}),
    lyrics("Subtitle", 14, 34, 362, 60, linesBefore=0, linesAfter=0, size=21, weight="600", color="#ffffffff", otherColor="#e6ffffff",
           align="center", overflow="wrap", transition="fade", transitionTime=220, highlight="none", outline="outline",
           outlineColor="#ff000000", fx=SUB_EDGE, pin={"h": "stretch", "v": "bottom"}),
], window={"resize": "free", "minWidth": 320, "maxWidth": 1200, "minHeight": 100, "maxHeight": 100, "songChange": "none",
           "clickEffect": "none"})

# Notebook Lyric Sheet (lined paper out of a ring binder) ──────────────────────────────────────
# Copying the lyrics into a notebook: the words are handwritten on the ruled lines (the lyrics'
# rows are exactly as far apart as the lines, so every word sits on one), the line being sung gets
# a pink highlighter stroke as it is sung and the ones already sung keep theirs. The album art is
# a photo taped in the corner; the controls are doodled in the margin.
NB_INK, NB_PENCIL, NB_RULE, NB_MARGIN, NB_MARKER = "#ff233a8c", "#ff8a8f9e", "#7a87a9d8", "#c7e0606e", "#8cff57b0"
NB_PITCH, NB_FIRST = 20, 74   # the ruled lines: every 20 px from y = 74
NB_ROWS = [NB_FIRST + NB_PITCH * k for k in range(9)]


def punched_page(w, h, holes, r=6.5, hx=12):
    """A sheet of paper with round holes punched down its left side (they show what is behind)."""
    d = "M0 0 H%g V%g H0 Z" % (w, h)
    for y in holes:
        d += " M%g %g A%g %g 0 1 0 %g %g A%g %g 0 1 0 %g %g Z" % (hx - r, y, r, r, hx + r, y, r, r, hx - r, y)
    return d


def wobbly_ring(s, k=0.9):
    """A circle drawn by hand around something: it overshoots where it closes."""
    c, r = s / 2, s / 2 - 2
    return ("M%g %g C%g %g %g %g %g %g C%g %g %g %g %g %g C%g %g %g %g %g %g C%g %g %g %g %g %g"
            % (c + r * 0.2, c - r, c + r * 0.85, c - r * 1.02, c + r * 1.04, c - r * 0.3, c + r * 0.98, c + r * 0.2,
               c + r * 0.9, c + r * 0.85, c + r * 0.2, c + r * 1.04, c - r * 0.35, c + r * 0.98,
               c - r * 0.98, c + r * 0.9, c - r * 1.06, c + r * 0.1, c - r * 0.86, c - r * 0.5,
               c - r * 0.6, c - r * 0.98, c - r * 0.05, c - r * 1.06 * k, c + r * 0.45, c - r * 0.92))


skin("lyric-notebook", "Notebook Lyric Sheet", "The lyrics copied into a school notebook: handwritten on the ruled lines, the line being sung gets a pink highlighter stroke as it is sung, the album art is a photo taped in the corner and the controls are doodled in the margin. Turn lyrics on in Settings → Music.",
     ["cute", "lyrics"], 340, 264, [
    frame("Page", 10, 10, 320, 244, shape="custom", path=punched_page(320, 244, (40, 122, 204)), viewBox="0 0 320 244", fillRule="evenodd",
          fillType="linear", angle=180, fill="#fffdfdfb", fill2="#fff5f6f2", strokeType="none",
          fx={"glow": 0.3, "glowColor": "#59000000", "blur": 10, "shadowY": 4}),
    frame("Ruled lines", 10, 10, 320, 244, shape="custom", path=" ".join("M0 %g H320" % (y - 10) for y in NB_ROWS),
          viewBox="0 0 320 244", fillType="none", stroke=NB_RULE, strokeWidth=1),
    frame("Margin line", 10, 10, 320, 244, shape="custom", path="M56 0 V244 M59 0 V244", viewBox="0 0 320 244", fillType="none",
          stroke=NB_MARGIN, strokeWidth=1),
    text("Title", 76, 56, 160, 23, "{title}", font=COMIC, size=18, weight="700", color=NB_INK, transition="typewriter"),
    # The heading is underlined twice in pen, a little crooked, the way you do in a notebook.
    frame("Underline", 76, 75, 120, 6, shape="custom", path="M1 2.4 C30 1.2 70 3.2 119 1.6 M6 5.2 C40 4.2 80 5.6 112 4.6",
          viewBox="0 0 120 6", fillType="none", stroke="#d9233a8c", strokeWidth=1.3),
    text("Artist", 76, 80, 160, 18, "{artist}", font=COMIC, size=14, color=NB_PENCIL, transition="typewriter"),
    # Rows 20 px apart with no space between them: wrapped or not, every row lands on a line (a
    # line is skipped after the heading, like in a notebook).
    lyrics("Lyrics", 76, 117, 238, 120, linesBefore=2, linesAfter=4, font=COMIC, size=17, weight="700", color=NB_INK,
           otherColor="#bf233a8c", pastColor="#a6233a8c", otherScale=1, align="left", overflow="wrap", lineSpacing=0, focus="upper",
           fadeEdges=True, distanceDim=0.45, highlight="auto", karaokeColor=NB_MARKER, highlightStyle="marker", sweepSoftness=0.3,
           scrollTime=520, stagger=True, gapIndicator="none"),
    frame("Photo", 246, 24, 70, 70, shape="rect", radius=1, fillType="solid", fill="#fffefefe", strokeType="none", rotation=5,
          fx={"glow": 0.25, "glowColor": "#4d000000", "blur": 4, "shadowY": 1}),
    cover("Album art", 250, 28, 62, 62, shape="rounded", radius=0, rotation=5, transition="fade",
          **blank("instant", "#ffdbe3f2", "#ff233a8c", accent="#ffffc59a")),
    frame("Tape", 236, 18, 34, 12, shape="rect", radius=1, fillType="solid", fill="#bfece6d2", stroke="#26b8ad90", strokeWidth=0.5,
          rotation=-32),
    frame("Tape 2", 290, 84, 34, 12, shape="rect", radius=1, fillType="solid", fill="#bfece6d2", stroke="#26b8ad90", strokeWidth=0.5,
          rotation=-28),
    # Doodles in the margin
    button("Previous", 34, 104, 24, "previous", style="plain", color=NB_INK, iconScale=0.62, hover="none", ripple=False),
    frame("Doodle ring", 30, 136, 32, 32, shape="custom", path=wobbly_ring(32), viewBox="0 0 32 32", fillType="none", stroke=NB_INK,
          strokeWidth=1.4),
    button("Play / pause", 32, 138, 28, "playpause", style="plain", color=NB_INK, iconScale=0.55, hover="none", ripple=False,
           press="squish"),
    button("Next", 34, 176, 24, "next", style="plain", color=NB_INK, iconScale=0.62, hover="none", ripple=False),
    button("Like", 34, 214, 24, "like", style="plain", color="#ffe0606e", activeColor="#ffe0465a", iconScale=0.62, press="bounce",
           ripple=False),
], window={"songChange": "none", "clickEffect": "none"})

SCALE_LATER.append("lyric-notebook")  # an object: it grows and shrinks as a whole

# Edge Ticker (a stock ticker under its glass bell, for the edge of the screen) ────────────────
# A slim strip that stands on the side of the screen: the ticker machine on top (the album art is
# its type wheel, turning under the glass), and the tape it prints hanging down, the line being
# sung printed along it in one line and read upward. The tape feeds down when the line changes;
# the song's name is printed at its end.
TT_PAPER, TT_INK, TT_BRASS = "#fff2efe6", "#ff2b2622", dict(fillType="linear", angle=90, fill="#ff8a6a2a", fill2="#fff0d38a", fill3="#ff96742c")


def bell_jar(w, h):
    return "M0 %g V%g C0 %g %g 0 %g 0 C%g 0 %g %g %g %g V%g Z" % (h, h * 0.45, h * 0.12, w * 0.18, w / 2, w * 0.82, w, h * 0.12, w, h * 0.45, h)


def torn_end(w, h, tooth=6, depth=4):
    n = int(w // tooth)
    step = w / n
    teeth = " ".join("L%.2f %g L%.2f %g" % (w - i * step - step / 2, h, w - (i + 1) * step, h - depth) for i in range(n))
    return "M0 0 H%g V%g %s Z" % (w, h - depth, teeth)


skin("edge-ticker", "Edge Ticker", "A stock ticker for the edge of your screen: the album art turns as the type wheel under the glass bell, and the line being sung is printed up the tape hanging from it. Drag the edge to scale it. Turn lyrics on in Settings → Music.",
     ["retro", "lyrics"], 80, 360, [
    frame("Ticker tape", 14, 104, 52, 248, shape="custom", path=torn_end(52, 248), viewBox="0 0 52 248", fillType="linear", angle=90,
          fill="#ffe6e2d6", fill2=TT_PAPER, fill3="#ffe9e5da", strokeType="none",
          fx={"glow": 0.3, "glowColor": "#59000000", "blur": 6, "shadowX": 1, "shadowY": 2}),
    # One line along the tape (a long one runs along it); the next comes out of the machine.
    lyrics("Lyrics", -46, 185, 172, 22, rotation=-90, linesBefore=0, linesAfter=0, font=MONO, size=15, weight="700", uppercase=True,
           color=TT_INK, otherColor="#b32b2622", align="right", overflow="marquee", transition="slideleft", transitionTime=480,
           highlight="none"),
    frame("Cut", 18, 289, 44, 2, shape="custom", path="M0 1 H44", viewBox="0 0 44 2", fillType="none", stroke="#802b2622", strokeWidth=1,
          dash="dashed", dashLength=2, dashGap=2),
    text("Song name", 18, 311, 44, 14, "{title}", font=MONO, size=10, weight="700", uppercase=True, color="#cc2b2622", rotation=-90,
         transition="none"),
    frame("Glass bell", 14, 8, 52, 62, shape="custom", path=bell_jar(52, 62), viewBox="0 0 52 62", fillType="linear", angle=100,
          fill="#59ffffff", fill2="#14ffffff", fill3="#40ffffff", stroke="#8cffffff", strokeWidth=1, gloss=0.35, glossSize=0.5,
          fx={"glow": 0.2, "glowColor": "#40000000", "blur": 6, "shadowY": 2}),
    frame("Post", 38, 50, 4, 18, shape="rect", radius=1, strokeType="none", **TT_BRASS),
    cover("Type wheel", 23, 22, 34, 34, shape="circle", spin=True, spinSeconds=4, borderWidth=2, borderColor="#ffc9a64e",
          **blank("vinyl", "#ff2b2622", "#fff2efe6", accent="#ffc9a64e", base="#ff2b2622")),
    frame("Plinth", 8, 66, 64, 32, shape="rect", radius=5, corners=[3, 3, 7, 7], strokeType="none", bevel=0.4, bevelSize=2, **TT_BRASS,
          fx={"glow": 0.3, "glowColor": "#66000000", "blur": 6, "shadowY": 2}),
    frame("Slot", 18, 96, 44, 4, shape="rect", radius=2, fillType="solid", fill="#ff1a140c", strokeType="none"),
    button("Play / pause", 16, 70, 24, "playpause", style="circle", bg="#ff2b2016", color="#fff0d38a", iconScale=0.5, hover="none",
           ripple=False, press="squish"),
    button("Next", 42, 72, 20, "next", style="circle", bg="#ff2b2016", color="#fff0d38a", iconScale=0.5, hover="none", ripple=False,
           press="squish"),
], window={"songChange": "none", "clickEffect": "none"})

SCALE_LATER.append("edge-ticker")  # an object: it grows and shrinks as a whole

# Neco Says (Neco singing in a comic panel) ─────────────────────────────────────────────────────
# Neco sits at the bottom of the panel and sings: the line being sung types itself into a speech
# bubble over its head, Neco's head bobs on the beat and its tail sways. A yellow caption box holds
# the song, the artist and the controls; Neco's name is on the tag on its collar.
NS_INK, NS_FUR, NS_PINK, NS_CAPTION = "#ff1d1726", "#fffdfaf6", "#fff4a3b8", "#ffffd84a"
NS_HARD = {"glow": 0, "glowColor": "#ff1d1726", "blur": 0.5, "shadowX": 3, "shadowY": 3}
NECO_HEAD = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 100">
<g stroke="#1d1726" stroke-width="3.2" stroke-linejoin="round" stroke-linecap="round">
<path d="M22 46 L17 9 Q18 4 23 6.5 L52 27 Z" fill="#fdfaf6"/>
<path d="M98 46 L103 9 Q102 4 97 6.5 L68 27 Z" fill="#fdfaf6"/>
<path d="M60 22 C89 22 109 38 109 60 C109 82 89 96 60 96 C31 96 11 82 11 60 C11 38 31 22 60 22 Z" fill="#fdfaf6"/>
</g>
<path d="M24 38 L21.5 14 L42 28 Z" fill="#f4a3b8"/>
<path d="M96 38 L98.5 14 L78 28 Z" fill="#f4a3b8"/>
<ellipse cx="30" cy="72" rx="9" ry="5.5" fill="#f4a3b8" opacity="0.55"/>
<ellipse cx="90" cy="72" rx="9" ry="5.5" fill="#f4a3b8" opacity="0.55"/>
<g fill="none" stroke="#1d1726" stroke-width="3.4" stroke-linecap="round">
<path d="M35 61 Q42 53 49 61"/>
<path d="M71 61 Q78 53 85 61"/>
</g>
<path d="M56.5 67 H63.5 L60 71 Z" fill="#e0708c" stroke="#1d1726" stroke-width="1.6" stroke-linejoin="round"/>
<path d="M53 76 Q60 72 67 76 Q66.5 88 60 88 Q53.5 88 53 76 Z" fill="#4a2234" stroke="#1d1726" stroke-width="2.4" stroke-linejoin="round"/>
<path d="M55.6 84 Q60 80 64.4 84 Q62.8 87 60 87 Q57.2 87 55.6 84 Z" fill="#f07c98"/>
<g stroke="#1d1726" stroke-width="1.6" stroke-linecap="round" opacity="0.8">
<path d="M14 66 L1 63"/><path d="M14 72 L2 74"/><path d="M106 66 L119 63"/><path d="M106 72 L118 74"/>
</g>
</svg>'''
NECO_BODY = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 76">
<path d="M20 74 C12 56 16 18 50 15 C84 18 88 56 80 74 Z" fill="#fdfaf6" stroke="#1d1726" stroke-width="3.2" stroke-linejoin="round"/>
<path d="M38 74 C36 62 42 50 50 50 C58 50 64 62 62 74" fill="none" stroke="#1d1726" stroke-width="2" stroke-linecap="round" opacity="0.35"/>
<path d="M27 74 C25 66 31 62 36 64 C40 66 41 71 40 74 Z" fill="#fdfaf6" stroke="#1d1726" stroke-width="2.6" stroke-linejoin="round"/>
<path d="M60 74 C59 71 60 66 64 64 C69 62 75 66 73 74 Z" fill="#fdfaf6" stroke="#1d1726" stroke-width="2.6" stroke-linejoin="round"/>
<path d="M24 22 Q50 34 76 22 L77 29 Q50 42 23 29 Z" fill="#e04a5a" stroke="#1d1726" stroke-width="2.4" stroke-linejoin="round"/>
<circle cx="50" cy="36" r="3" fill="none" stroke="#1d1726" stroke-width="2"/>
</svg>'''
NECO_TAIL = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 70">
<path d="M6 66 C26 63 34 46 28 28 C25 17 29 8 36 7" fill="none" stroke="#1d1726" stroke-width="11" stroke-linecap="round"/>
<path d="M6 66 C26 63 34 46 28 28 C25 17 29 8 36 7" fill="none" stroke="#fdfaf6" stroke-width="5.4" stroke-linecap="round"/>
</svg>'''
skin("neco-says", "Neco Says", "Neco sings along in a comic panel: the line being sung types itself into a speech bubble over its head, it bobs its head on the beat and the song's name is in the caption box. Turn lyrics on in Settings → Music.",
     ["cute", "lyrics"], 390, 252, [
    frame("Speech bubble", 30, 10, 348, 110, shape="bubble", radius=26, bump=18, fillType="solid", fill="#fffffdf8", stroke=NS_INK,
          strokeWidth=2.5, fx=NS_HARD),
    lyrics("Words", 56, 22, 296, 68, linesBefore=0, linesAfter=0, font=ROUND, size=19, weight="600", color=NS_INK,
           otherColor="#ff6d6478", align="center", overflow="wrap", transition="typewriter", transitionTime=650, highlight="none"),
    frame("Caption box", 156, 134, 222, 110, shape="rect", radius=2, fillType="solid", fill=NS_CAPTION, stroke=NS_INK, strokeWidth=2.5,
          fx=NS_HARD),
    text("Title", 172, 144, 190, 22, "{title}", font=ROUND, size=16, weight="700", color=NS_INK, transition="typewriter"),
    text("Artist", 172, 166, 190, 18, "{artist}", font=ROUND, size=12, weight="500", color="#bf1d1726", transition="typewriter"),
    progress("Progress", 172, 188, 190, 8, style="line", thickness=2.5, color=NS_INK, color2=NS_INK, track="#401d1726", knob=False),
    button("Previous", 174, 202, 28, "previous", style="plain", color=NS_INK, iconScale=0.62),
    button("Play / pause", 208, 198, 36, "playpause", style="circle", bg=NS_INK, color=NS_CAPTION, iconScale=0.48, press="squish"),
    button("Next", 250, 202, 28, "next", style="plain", color=NS_INK, iconScale=0.62),
    button("Like", 334, 202, 28, "like", style="plain", color=NS_INK, activeColor="#ffe04a5a", iconScale=0.6, press="bounce"),
    sticker("Tail", 110, 178, 34, 60, "asset:neco-tail", anim={"type": "sway", "speed": 0.45, "amount": 0.7, "beatSync": True}),
    sticker("Body", 32, 176, 100, 76, "asset:neco-body"),
    frame("Collar tag", 54, 214, 56, 18, shape="rect", radius=7, fillType="linear", angle=180, fill="#fff7d36b", fill2="#ffe0ad35",
          stroke=NS_INK, strokeWidth=2),
    text("Name tag", 58, 214, 48, 18, "Neco", font=ROUND, size=10, weight="700", align="center", color=NS_INK, transition="none"),
    sticker("Head", 26, 122, 112, 93, "asset:neco-head", react={"source": "beat", "rotate": 5, "bounce": 2}),
], window={"songChange": "pop", "songChangeStrength": 0.5, "clickEffect": "none"},
     assets={"neco-head": svg_uri(NECO_HEAD), "neco-body": svg_uri(NECO_BODY), "neco-tail": svg_uri(NECO_TAIL)})

SCALE_LATER.append("neco-says")  # an object: it grows and shrinks as a whole

# Bus Destination Sign (the amber board over a bus windscreen) ─────────────────────────────────
# A dot-matrix board in a black housing: the line being sung is the destination on the big row,
# and it flips over to the next one like the dots of the board turning, and the song and the
# artist run along the small row under it. The time played is on the little clock on the housing, and three rubber keys
# below the board play and skip.
BUS_AMBER, BUS_AMBER_DIM, BUS_BOARD = "#ffffa524", "#ccd98a1e", "#ff1c1810"
BUS_LED = {"glow": 0.55, "glowColor": "#b3ff8c00", "blur": 6}
BUS_KEY = dict(style="rounded", radius=0.3, bg="#ff2c2e33", color="#ffb3b6bd", iconScale=0.5, bevel=0.45, hover="none", ripple=False,
               press="squish")


def dot_grid(w, h, pitch=3.0):
    """The dark gaps between the lamps of a dot-matrix board: across and down, every `pitch` px."""
    rows = " ".join("M0 %.2f H%g" % (y * pitch, w) for y in range(int(h / pitch) + 1))
    cols = " ".join("M%.2f 0 V%g" % (x * pitch, h) for x in range(int(w / pitch) + 1))
    return rows + " " + cols


skin("bus-sign", "Bus Destination Sign", "The amber dot-matrix sign over a bus windscreen: the line being sung is the destination, flipping over to the next one like the board's dots, and the song and the artist run along the small row below. Turn lyrics on in Settings → Music.",
     ["retro", "lyrics"], 390, 168, [
    frame("Housing", 10, 10, 370, 148, shape="rect", radius=12, fillType="linear", angle=180, fill="#ff2e3035", fill2="#ff18191c",
          stroke="#ff0b0b0d", strokeWidth=1, bevel=0.3, bevelSize=3, fx={"glow": 0.45, "glowColor": "#99000000", "blur": 12, "shadowY": 5}),
    frame("Board", 22, 22, 346, 88, shape="rect", radius=4, fillType="solid", fill=BUS_BOARD, strokeType="none", bevel=0.6,
          bevelStyle="sunken", bevelSize=3),
    lyrics("Destination", 32, 26, 326, 56, linesBefore=0, linesAfter=0, font=PIXEL, size=26, color=BUS_AMBER, otherColor=BUS_AMBER_DIM,
           align="center", overflow="wrap", transition="flip", transitionTime=360, highlight="none", fx=BUS_LED),
    text("Song", 32, 84, 196, 23, "{title}", font=PIXEL, size=18, color=BUS_AMBER, fx=BUS_LED, transition="flip", transitionTime=360),
    text("Artist", 234, 84, 124, 23, "{artist}", font=PIXEL, size=18, align="right", color=BUS_AMBER_DIM, fx=BUS_LED, transition="flip",
         transitionTime=360),
    frame("Lamps", 22, 22, 346, 88, shape="custom", path=dot_grid(346, 88, 2.5), viewBox="0 0 346 88", fillType="none", stroke="#8c100e09",
          strokeWidth=0.75),
    frame("Glass", 22, 22, 346, 88, shape="rect", radius=4, fillType="linear", angle=160, fill="#14ffffff", fill2="#00ffffff",
          stroke="#26ffffff", strokeWidth=1),
    frame("Clock window", 26, 118, 62, 22, shape="rect", radius=3, fillType="solid", fill=BUS_BOARD, strokeType="none", bevel=0.6,
          bevelStyle="sunken", bevelSize=2),
    text("Clock", 26, 117, 62, 24, "{position}", font=PIXEL, size=19, align="center", color=BUS_AMBER, fx=BUS_LED, transition="none"),
    button("Previous", 278, 116, 26, "previous", **BUS_KEY),
    button("Play / pause", 308, 116, 26, "playpause", **BUS_KEY),
    button("Next", 338, 116, 26, "next", **BUS_KEY),
], window={"songChange": "none", "clickEffect": "none"})
SCALE_LATER.append("bus-sign")  # an object: it grows and shrinks as a whole


# =============================================================================================
# Resizing. Windows and cards resize like real windows: the frame keeps its corners and border,
# a title bar keeps its height and its buttons keep their size and corner, and what is inside
# adapts (text columns, progress bars and spectrums stretch, art keeps its size, controls stay
# with their side). Objects (a cassette, a radio, a lamp…) grow and shrink as a whole instead.
# =============================================================================================

def auto_pins(data, title_bar=0, overrides=None):
    """Picks each element's constraints from where it sits (explicit pins are kept).

    Each thing keeps to the side it hugs inside its own column: the space between the edges
    of the frame that holds it and the cover (or other fixed block) beside it. So a row of
    buttons under a title that starts after the cover stays left-aligned with that title, a
    clock tucked in the right of a screen stays there, and anything inside a frame that does
    not stretch moves with that frame."""
    W, H = data["canvas"]["width"], data["canvas"]["height"]
    overrides = overrides or {}
    els = data["elements"]

    def box(e):
        return (e["x"], e["y"], e["x"] + e["w"], e["y"] + e["h"])

    def inside(a, b):
        return a[0] >= b[0] - 0.5 and a[1] >= b[1] - 0.5 and a[2] <= b[2] + 0.5 and a[3] <= b[3] + 0.5

    def ring(e):
        return e["type"] == "visualizer" and e["props"].get("style") in ("radial", "circle")

    holders = [e for e in els if e["type"] == "frame" and e["w"] >= 40 and e["h"] >= 30]

    def holder(b, skip):
        fits = [f for f in holders if f not in skip and inside(b, box(f)) and f["w"] * f["h"] > (b[2] - b[0]) * (b[3] - b[1])]
        return min(fits, key=lambda f: f["w"] * f["h"], default=None)

    # Fixed blocks that make a column's edge: the cover (or orb) and the frames it sits in.
    blocks = [e for e in els if e["type"] in ("cover", "orb")]
    blocks += [f for f in holders if f["w"] < 0.45 * W and any(inside(box(c), box(f)) for c in blocks)]

    def span(b, skip, row=False):
        """The column around box b: its holder's edges, narrowed by the cover beside it."""
        c = holder(b, skip)
        cb = box(c) if c else (0, 0, W, H)
        lo, hi = cb[0], cb[2]
        for o in els:
            # (for a row of buttons, a small frame beside it, like a label block, makes an edge too)
            solid = o in blocks or ring(o) or (row and o["type"] == "frame" and o["w"] < 0.45 * W and not inside(b, box(o)))
            if o in skip or not solid or not inside(box(o), cb):
                continue
            ob = box(o)
            if ob[3] <= b[1] or ob[1] >= b[3]:
                continue
            if ob[2] <= b[0] + 1:
                lo = max(lo, ob[2])
            elif ob[0] >= b[2] - 1:
                hi = min(hi, ob[0])
        return c, lo, hi

    def side(b, skip, row=False):
        c, lo, hi = span(b, skip, row)
        if c and c.get("pin") and c["pin"]["h"] != "stretch":
            return c["pin"]["h"]
        lg, rg = b[0] - lo, hi - b[2]
        if lg <= rg * 0.6:
            return "left"
        if rg <= lg * 0.6:
            return "right"
        return "center"

    panels = [e for e in els if e["type"] == "frame" and e["w"] >= 0.75 * W and e["h"] >= 0.6 * H]
    # Big frames first: what sits inside follows them.
    order = sorted(els, key=lambda e: (e["type"] != "frame", -(e["w"] * e["h"])))
    for e in order:
        if e["name"] in overrides:
            e["pin"] = overrides[e["name"]]
            continue
        if e.get("pin"):
            continue
        b, t = box(e), e["type"]
        c, lo, hi = span(b, [e])
        if c and c.get("pin") and c["pin"]["h"] != "stretch":
            hp = c["pin"]["h"]
        elif t == "particles" or e["w"] >= 0.75 * W or (t == "frame" and e["w"] >= 0.45 * W):
            hp = "stretch"
        elif t in ("text", "progress") and e["w"] >= 0.5 * (hi - lo) or (t == "visualizer" and not ring(e) and e["w"] >= 0.3 * W):
            hp = "stretch"
        else:
            hp = side(b, [e])
        if t == "particles" or e["h"] >= 0.75 * H or e in panels:
            vp = "stretch"
        elif title_bar and e["y"] + e["h"] <= title_bar + 1:
            vp = "top"
        elif t in ("sticker", "frame", "visualizer") and any(b[1] <= f["y"] + 6 for f in panels if f is not e):
            vp = "top"      # a bow or a ghost sitting on the top edge stays on it
        elif t in ("sticker", "frame", "visualizer") and any(b[3] >= f["y"] + f["h"] - 6 for f in panels if f is not e):
            vp = "bottom"   # so does a floor along the bottom
        else:
            vp = "center"
        e["pin"] = {"h": hp, "v": vp}
    # Rows of controls move as one block (prev · play · next stay together): buttons on the same
    # line, close to each other, all take the side of the block.
    small = [e for e in els if e["type"] in ("button", "volume") and e["w"] <= 64 and e["name"] not in overrides]
    groups = []
    for e in sorted(small, key=lambda e: e["x"]):
        cy = e["y"] + e["h"] / 2
        for g in groups:
            last = g[-1]
            if abs((last["y"] + last["h"] / 2) - cy) <= 8 and e["x"] - (last["x"] + last["w"]) <= 26:
                g.append(e)
                break
        else:
            groups.append([e])
    for g in groups:
        if len(g) < 2:
            continue
        gb = (min(e["x"] for e in g), min(e["y"] for e in g), max(e["x"] + e["w"] for e in g), max(e["y"] + e["h"] for e in g))
        c, lo, hi = span(gb, g, row=True)
        if not (c and c.get("pin") and c["pin"]["h"] != "stretch") and gb[2] - gb[0] >= 0.75 * (hi - lo):
            # A row as wide as its column (♡ · ⏮ ⏯ ⏭ · 🔊): its ends stay with the column's
            # edges and the middle stays in the middle.
            third = (hi - lo) / 3
            parts = [[g[0]]]
            for a, e in zip(g, g[1:]):
                if e["x"] - (a["x"] + a["w"]) > 12:
                    parts.append([])
                parts[-1].append(e)
            for part in parts:
                mid = (part[0]["x"] + part[-1]["x"] + part[-1]["w"]) / 2
                hp = "left" if mid < lo + third else "right" if mid > hi - third else "center"
                for e in part:
                    e["pin"] = dict(e["pin"], h=hp)
            continue
        hp = side(gb, g, row=True)
        for e in g:
            e["pin"] = dict(e["pin"], h=hp)


def make_free(id_, min_w=1.0, max_w=2.0, min_h=1.0, max_h=1.3, title_bar=0, overrides=None):
    data = next(d for i, d in T if i == id_)
    auto_pins(data, title_bar, overrides)
    W, H = data["canvas"]["width"], data["canvas"]["height"]
    w = data.setdefault("window", {})
    w.update(resize="free", minWidth=round(W * min_w), maxWidth=round(W * max_w), minHeight=round(H * min_h), maxHeight=round(H * max_h))


def make_scale(id_, min_k=0.7, max_k=2.2):
    data = next(d for i, d in T if i == id_)
    W = data["canvas"]["width"]
    w = data.setdefault("window", {})
    w.update(resize="scale", minWidth=round(W * min_k), maxWidth=round(W * max_k))
    for k in ("minHeight", "maxHeight"):
        w.pop(k, None)


LEFT_TOP, RIGHT_TOP, STRETCH_TOP = {"h": "left", "v": "top"}, {"h": "right", "v": "top"}, {"h": "stretch", "v": "top"}
# Cards and windows
# The ones whose rows are already tight only grow; the rest can also get a bit narrower.
for _id in ["fluffy-cloud", "neon-hud", "aero-bubble", "lcd-deck", "lofi-cafe"]:
    make_free(_id)
make_free("neon-sign", min_w=0.85)
make_free("pixel-retro")   # (no narrower: the row of hearts keeps its size)
make_free("vinyl-deck", overrides={"Tonearm": {"h": "left", "v": "center"}, "Pivot": {"h": "left", "v": "center"}})
make_free("synthwave", overrides={**{n: {"h": "left", "v": "bottom"} for n in ("Album art", "Sun warmth", "Sun slices")},
                                  "Horizon": {"h": "stretch", "v": "bottom"},
                                  **{n: LEFT_MID for n in ("Previous", "Play / pause", "Next", "Like")}})
make_free("terminal", min_w=0.85, title_bar=33, overrides={"Close": RIGHT_TOP, "Minimize": RIGHT_TOP, "Menu": RIGHT_TOP,
                                                "Path": LEFT_TOP, **{n: LEFT_MID for n in ("Previous", "Play / pause", "Next")}})
make_free("classic-98", min_w=0.85, title_bar=34, overrides={"Caption": STRETCH_TOP, "Menu": LEFT_TOP,
                                                                "Grip": {"h": "right", "v": "bottom"}})
# The screen and the playlist take the extra height; the rows stay at the top, the seek bar and
# the transport along the bottom.
_BOTTOM = lambda h: {"h": h, "v": "bottom"}
make_free("luna", title_bar=42, overrides={
    "Icon": LEFT_TOP, "Icon hole": LEFT_TOP, "Caption": STRETCH_TOP, **{n: RIGHT_TOP for n in ("Key capsule", "Key dividers", "Minimize", "Menu", "Close")},
    "Screen": {"h": "left", "v": "stretch"}, "Playlist": STRETCH, **{n: STRETCH_TOP for n in ("Selected row", "Title", "Artist", "Album", "Row stripe")},
    "Length": RIGHT_TOP, "Seek": _BOTTOM("stretch"), "Like": _BOTTOM("right"), "Volume": _BOTTOM("right"),
    **{n: _BOTTOM("left") for n in ("Transport", "Previous", "Play / pause", "Next", "Time")}})
make_free("aero-meadow", min_w=0.85, overrides={"Screen": {"h": "stretch", "v": "center"}, "Status bar": {"h": "stretch", "v": "center"},
                                    "Notes": {"h": "right", "v": "center"}})
make_free("webcore")
make_free("swiss")
# Taller, the lyrics get the room: the song stays at the top and the progress at the bottom.
make_free("lyrics-card", min_w=0.85, max_w=1.8, max_h=1.5,
          overrides={"Album art": LEFT_TOP, "Title": STRETCH_TOP, "Artist": STRETCH_TOP, "Play / pause": RIGHT_TOP,
                     "Lyrics": STRETCH, "Progress": {"h": "stretch", "v": "bottom"}})
# The players that were already resizable keep their own constraints; they only never get
# shorter than designed (their rows would not fit).
for _id in ["living-cover", "frosted-glass"]:
    data = next(d for i, d in T if i == _id)
    data["window"]["minHeight"] = data["canvas"]["height"]
# Objects: they scale as a whole
for _id in ["matcha", "midnight", "night-drive", "ocean", "prism", "rgb-gamer", "sakura", "spooky", "strawberry-milk", "school-binder", "aero-glass", "album-card", "aurora", "bubblegum", "clean-card", "cyber-glitch", "glossy-blue", "lakeside", "cassette", "jelly", "lava-lamp", "polaroid", "kitty-window", "pulse", "retro-radio", "sky-gadget", "glossy-green",
            "pocket-mp3", "cd-player", "chrome-y2k", "glitter-profile", "bass-orb", "neon-alley"] + SCALE_LATER:
    make_scale(_id)


# Volume cards that pop up above their button are as tall as the room above them allows.
for _id, data in T:
    frames = [e for e in data["elements"] if e["type"] == "frame"]
    panel = max(frames, key=lambda e: e["w"] * e["h"], default=None)
    top = panel["y"] if panel else 0
    for e in data["elements"]:
        p = e["props"]
        if e["type"] == "volume" and p.get("style") == "bubble" and p.get("direction") == "up":
            # ...and never over the buttons up there (a window's title bar)
            roof = max([top] + [b["y"] + b["h"] for b in data["elements"] if b["type"] == "button" and b["y"] + b["h"] <= e["y"]
                                and b["x"] < e["x"] + e["w"] and b["x"] + b["w"] > e["x"]])
            p["length"] = int(min(p.get("length", 110), e["y"] - 6 - roof - 8))
            assert p["length"] >= 56, (_id, p["length"])

# =============================================================================================
# Gallery order: the most characterful objects first, the plain everyday bars last (the default
# player, Fluffy Cloud, is set in skinmanager.h). Templates added by hand to skins/ that are not
# listed here go at the end, in alphabetical order.
ORDER = ["bubblegum", "clean-card", "midnight", "night-drive", "cassette", "school-binder", "fluffy-cloud", "lava-lamp",
         "album-card", "neco-says", "polaroid", "neon-alley", "retro-radio", "jelly", "matcha", "pocket-mp3", "cd-player",
         "ocean", "lyric-notebook", "karaoke-tv", "bus-sign", "synthwave", "strawberry-milk", "glossy-green", "kitty-window",
         "spooky", "lofi-cafe", "sakura", "pulse", "rgb-gamer", "terminal", "pixel-retro", "cyber-glitch", "neon-sign",
         "vinyl-deck", "prism", "bass-orb", "neon-hud", "lakeside", "chrome-y2k", "glitter-profile", "webcore", "lcd-deck",
         "glossy-blue", "classic-98", "luna", "aero-bubble", "aero-glass", "sky-gadget", "aero-meadow", "swiss", "lyrics-card",
         "subtitle-strip", "edge-ticker", "aurora", "living-cover", "square-widget", "frosted-glass", "tiny-pill", "mini-bubble",
         "bare-text"]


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
