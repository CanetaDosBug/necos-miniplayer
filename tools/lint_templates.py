#!/usr/bin/env python3
"""Checks the built-in templates (skins/*.neco) for layout problems before they ship.

    python3 tools/lint_templates.py [skins/*.neco]

It looks for what is easy to get wrong when placing elements by hand:
  * content (text, buttons, progress, art…) too close to the real edge of its panel. The edge is
    the drawn outline: the valleys of a cloud or scallop, the notches of a ticket, the arcs of a
    rounded corner, the cut corners of a chamfer, the inside of an ellipse;
  * content that isn't vertically centered in its panel;
  * text boxes too short for their font, progress knobs taller than their box;
  * controls overlapping each other, elements leaving the canvas, volume sliders that open
    outside the panel;
  * no room around the panel for its glow/shadow;
  * canvas too big to preview at 1:1 in the gallery (390 × 264, or 96 × 360 for a slim edge bar);
    fonts that are not bundled.
"""
import json
import math
import sys
from pathlib import Path

BUNDLED_FONTS = {"", "Adwaita Sans", "Adwaita Mono", "Fantasque Sans Mono", "Noto Serif", "Selawik", "DSEG7 Classic", "VT323", "Comic Neue",
                 "Fredoka", "Pacifico", "Quicksand", "Manrope", "Orbitron", "Press Start 2P"}
CONTENT = {"text", "lyrics", "cover", "progress", "button", "volume", "visualizer", "orb", "liquid"}
MAX_W, MAX_H = 390, 264
# A slim bar for the edge of the screen lives on its length: it may stand taller, up to what the
# gallery still shows at 1:1 (it only shrinks players over 480 × 360).
SLIM_W, SLIM_MAX_H = 96, 360
MIN_PAD = 16          # content to a straight panel edge
CURVE_PAD = 12        # content to a curved or notched edge (valleys, arcs, cut corners)
MIN_OUTER = 6         # panel to canvas edge (glow room)
CENTER_SLACK = 6      # allowed difference between the space above and below the content

# Elements that are meant to go edge to edge (backgrounds, rays, decorations), by template.
EXEMPT = {
    "album-card": {"Progress"},                 # the ring goes around the label, the adapter sits inside it
    "aurora": {"Aurora", "Aurora veil"},        # the northern lights fill the sky edge to edge
    "bass-orb": {"Rays", "Progress"},           # the spectrum rays and the progress ring go around the orb
    "neon-hud": {"Background spectrum"},
    "cyber-glitch": {"Tracking noise"},           # the noise band runs across the whole screen
    "jelly": {"Shimmer"},                       # the spectrum shimmers inside the jelly, over its layers
    "lava-lamp": {"Lava"},                      # blobs drift inside their box, never to its corners
    "terminal": {"Close", "Minimize", "Menu", "Path"},  # the title bar, like a real window's
    "classic-98": {"Caption", "Minimize", "Close", "Menu"},
    "luna": {"Caption", "Minimize", "Menu", "Close", "Icon"},
    "aero-bubble": {"Ring"},                    # the progress ring goes around the play orb
    "lofi-cafe": {"Coffee ring"},               # the cup's ring goes around the play button
    "chrome-y2k": {"Holo aura"},                # the liquid glow around the chrome body
    "neon-alley": {"Night"},                    # the shade over the photo, as big as it
    "living-cover": {"Album art"},              # the art fills the left of the card, edge to edge
    "lyric-notebook": {"Underline"},            # the pen underline is the song's progress, right under the title
}
# Content that is meant to sit lower or higher than the middle (scenery takes part of the panel).
NOT_CENTERED = {
    "synthwave": "the ground under the horizon is scenery",
    "terminal": "the title bar takes the top of the window",
    "aurora": "the hills are ground along the bottom of the night sky",
    "classic-98": "the title bar takes the top of the window",
    "luna": "the title bar takes the top of the window",
    "night-drive": "the road runs along the bottom of the night, under the sign",
    "sakura": "the fortune hangs on its string from a branch above the picture",
    "cassette": "the opening for the tape heads runs along the cassette's bottom edge",
    "neon-alley": "the song's sign hangs on two wires from the top of the street",
}
# Objects drawn as a scene (a sleeve beside its record, a machine on its stand): there is no single
# panel that holds everything, so the panel padding and centering checks don't apply. The rest does.
SCENES = {
    "lava-lamp": "a lamp: cap, glass and a flared base, with the song and the controls on the base",
    "bass-orb": "an orb on its own over the wallpaper, the song under it: there is no panel",
    "album-card": "the sleeve and the record half out of it sit side by side",
    "bubblegum": "a glass globe on a stand: the controls are on the stand, the art inside the globe",
    "glossy-green": "a can standing up: the ring-pull is on its lid and the song sits on its paper band",
    "strawberry-milk": "a milk carton: the level window is on its side, the straw and the bow on its top",
    "midnight": "a building standing on its street: the door and the curb are at the bottom of the night",
    "ocean": "a porthole and a life ring on a ship's wall, the brass plate under them",
    "matcha": "a tea tin under its lid: the seam fills in as the song plays, the controls are printed on the label",
    "neco-says": "a comic panel: Neco, its speech bubble and a caption box, each on its own over the wallpaper",
    "edge-ticker": "a ticker under its glass bell and the tape it prints hanging below: the print runs along the narrow strip",
}
# Compact players: an even ring of 8px around the content looks right at that size.
COMPACT_PAD = {"tiny-pill": 8, "daylight": 8, "night-shift": 8}


# Things that must not end up on top of each other when the player is resized.
RESIZE_SOLID = {"button", "volume", "progress", "text", "lyrics", "cover", "visualizer"}


def rect(e):
    """The box an element takes on screen. One turned a quarter (text running down a can or a
    paper strip) takes its turned box: elements turn around their center. A slight tilt (a stamp
    at an angle) keeps its own box, which is close enough."""
    x, y, w, h = e["x"], e["y"], e["w"], e["h"]
    if abs(math.sin(math.radians(e.get("rotation") or 0))) > 0.99:
        cx, cy = x + w / 2, y + h / 2
        return (cx - h / 2, cy - w / 2, cx + h / 2, cy + w / 2)
    return (x, y, x + w, y + h)


def overlap(a, b):
    return min(a[2], b[2]) - max(a[0], b[0]) > 1 and min(a[3], b[3]) - max(a[1], b[1]) > 1


def corner_radii(p, w, h):
    """Per-corner radii of a rect frame, scaled down like CSS when they don't fit."""
    rs = p.get("corners") or [p.get("radius", 22)] * 4
    rs = [max(0.0, float(r)) for r in rs]
    f = 1.0
    for a, b, side in ((rs[0], rs[1], w), (rs[3], rs[2], w), (rs[0], rs[3], h), (rs[1], rs[2], h)):
        if a + b > side:
            f = min(f, side / (a + b))
    return [r * f for r in rs]


def is_round(e):
    p = e.get("props") or {}
    t = e["type"]
    return (t == "cover" and p.get("shape") == "circle") or t in ("orb", "button") or \
        (t == "volume" and p.get("style", "pill") in ("pill", "bubble", "knob")) or \
        (t == "progress" and p.get("style") == "ring") or (t == "visualizer" and p.get("style") in ("radial", "circle"))


def outline_points(e):
    """Points on the drawn outline of an element: a box (with its own rounded corners), the glyph
    band of a text, or a circle."""
    x0, y0, x1, y1 = rect(e)
    p = e.get("props") or {}
    if e["type"] == "text":
        # Glyphs fill about one font size, centered in the box.
        inset = max(0.0, (e["h"] - p.get("size", 16)) / 2)
        y0, y1 = y0 + inset, y1 - inset
    if e["type"] == "cover" and p.get("shape", "rounded") == "rounded":
        rs = p.get("corners") or [p.get("radius", 14)] * 4
        rs = [min(float(r), (x1 - x0) / 2, (y1 - y0) / 2) for r in rs]
        centers = ((x0 + rs[0], y0 + rs[0]), (x1 - rs[1], y0 + rs[1]), (x1 - rs[2], y1 - rs[2]), (x0 + rs[3], y1 - rs[3]))
        starts = (180, 270, 0, 90)
        return tuple((cx + rs[i] * math.cos(math.radians(starts[i] + k * 22.5)), cy + rs[i] * math.sin(math.radians(starts[i] + k * 22.5)))
                      for i, (cx, cy) in enumerate(centers) for k in range(5))
    if not is_round(e):
        return ((x0, y0), (x1, y0), (x1, y1), (x0, y1))
    cx, cy, r = (x0 + x1) / 2, (y0 + y1) / 2, min(x1 - x0, y1 - y0) / 2
    return tuple((cx + r * math.cos(a * math.pi / 12), cy + r * math.sin(a * math.pi / 12)) for a in range(24))


def edge_problems(e, panel_el, curve_pad=CURVE_PAD, straight_pad=MIN_PAD):
    """How far `e` is from the drawn outline of the panel, minus what it needs. Returns messages."""
    p = panel_el.get("props") or {}
    shape = p.get("shape", "rect")
    X0, Y0, X1, Y1 = rect(panel_el)
    W, H = X1 - X0, Y1 - Y0
    x0, y0, x1, y1 = rect(e)
    out = []
    # Straight sides, pushed in by whatever the outline does on that side.
    ins = {"l": 0.0, "t": 0.0, "r": 0.0, "b": 0.0}
    bump = p.get("bump", 16)
    if shape in ("cloud", "scallop"):
        b = max(3, min(bump, W / 4, H / 4)) * (1.15 if shape == "cloud" else 1)
        ins = {k: b for k in ins}
    elif shape == "wave":
        a = max(1, min(bump / 2, H / 6)) * 2
        ins.update(t=a, b=a)
    elif shape == "ticket":
        r = max(0, min(p.get("radius", 22), W / 4, H / 4))
        notch = max(2, min(bump, H / 2 - r - 1))
        ins.update(l=notch, r=notch)
    elif shape == "bubble":
        ins["b"] = max(4, min(bump, H / 3))
    elif shape == "tech":
        c = max(4, min(p.get("radius", 22), W / 3, H / 2))
        notch = min(c / 2.5, H / 6)
        mid, a = X0 + W / 2, W * 0.14
        if x1 > mid - a - notch and x0 < mid + a + notch:
            ins["t"] = notch
    pads = {"l": x0 - X0 - ins["l"], "t": y0 - Y0 - ins["t"], "r": X1 - x1 - ins["r"], "b": Y1 - y1 - ins["b"]}
    for side, pad in pads.items():
        need = curve_pad if ins[side] > 0 else straight_pad
        if pad < need:
            what = {"l": "left", "t": "top", "r": "right", "b": "bottom"}[side]
            out.append(f"'{e['name']}' is {pad:g}px from the {what} edge of the panel (needs {need})")
    # Curved corners and round panels: the outline of the element must stay inside the panel's.
    pts = outline_points(e)
    if shape in ("rect", "bubble", "ticket", "squircle"):
        if shape == "rect":
            rs = corner_radii(p, W, H)
        elif shape == "squircle":
            rs = [min(W, H) * 0.32] * 4
        else:
            r = max(0, min(p.get("radius", 22), W / 2, H / 2))
            rs = [r] * 4
        body_bottom = Y1 - ins["b"] if shape == "bubble" else Y1
        centers = ((X0 + rs[0], Y0 + rs[0]), (X1 - rs[1], Y0 + rs[1]), (X1 - rs[2], body_bottom - rs[2]), (X0 + rs[3], body_bottom - rs[3]))
        worst = None
        for px, py in pts:
            for i, (cx, cy) in enumerate(centers):
                inside_zone = (px < cx if i in (0, 3) else px > cx) and (py < cy if i in (0, 1) else py > cy)
                if inside_zone and rs[i] > 0:
                    room = rs[i] - math.hypot(px - cx, py - cy)
                    worst = room if worst is None else min(worst, room)
        if worst is not None and worst < curve_pad:
            out.append(f"'{e['name']}' is {worst:.0f}px from a rounded corner of the panel (needs {curve_pad})")
    elif shape in ("chamfer", "tech"):
        if shape == "chamfer":
            c = max(0, min(p.get("radius", 22), W / 2, H / 2))
            cuts = [c] * 4
        else:
            c = max(4, min(p.get("radius", 22), W / 3, H / 2))
            cuts = [c, c / 3, c, c / 3]
        corners = ((X0, Y0), (X1, Y0), (X1, Y1), (X0, Y1))
        worst = min((abs(px - cx) + abs(py - cy) - cuts[i]) / math.sqrt(2) for px, py in pts for i, (cx, cy) in enumerate(corners))
        if worst < curve_pad:
            out.append(f"'{e['name']}' is {worst:.0f}px from a cut corner of the panel (needs {curve_pad})")
    elif shape in ("circle", "blob"):
        k = 1.0 if shape == "circle" else 0.82
        cx, cy, a, b = (X0 + X1) / 2, (Y0 + Y1) / 2, W / 2 * k - curve_pad, H / 2 * k - curve_pad
        for px, py in pts:
            if a <= 0 or b <= 0 or ((px - cx) / a) ** 2 + ((py - cy) / b) ** 2 > 1.0001:
                out.append(f"'{e['name']}' pokes out of the round panel")
                break
    return out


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


def sizes_to_check(skin):
    """The designed size, plus the corners of the size range of a freely resizable player."""
    c = skin["canvas"]
    W, H = c["width"], c["height"]
    w = skin.get("window") or {}
    if w.get("resize") != "free":
        return [(W, H)]
    lo_w, hi_w = w.get("minWidth", round(W * 0.7)), w.get("maxWidth", round(W * 2.5))
    lo_h, hi_h = w.get("minHeight", round(H * 0.7)), w.get("maxHeight", round(H * 2.5))
    return sorted({(W, H), (lo_w, lo_h), (hi_w, hi_h), (lo_w, hi_h), (hi_w, lo_h)})


def lint(path):
    skin = json.loads(Path(path).read_text())
    sid = Path(path).stem
    problems = []
    canvas = skin["canvas"]
    W, H = canvas["width"], canvas["height"]
    slim = W <= SLIM_W and H <= SLIM_MAX_H
    if (W > MAX_W or H > MAX_H) and not slim:
        problems.append(f"canvas {W}×{H} is larger than {MAX_W}×{MAX_H} (won't preview at 1:1; a slim bar up to {SLIM_W} wide "
                        f"may be {SLIM_MAX_H} tall)")
    # props/fx/react/anim are objects: anything else is dropped when the app loads the template
    # (a liquid's "react" swell is a prop, not the element-level reaction).
    win = skin.get("window") or {}
    zoom = win.get("minWidth", round(W * 0.6)) / W if win.get("resize") == "scale" else 1
    for e in skin["elements"]:
        if e["type"] == "button" and min(e["w"], e["h"]) * zoom < 24 - 1e-6:
            problems.append(f"'{e['name']}' needs a hit area of at least 24×24")
        for group in ("props", "fx", "react", "anim"):
            if not isinstance(e.get(group, {}), dict):
                problems.append(f"'{e['name']}' has a {group} that is not an object ({e[group]!r}), the app drops it")
    exempt = EXEMPT.get(sid, set())
    solid = [i for i, e in enumerate(skin["elements"]) if e["type"] in RESIZE_SOLID and e["name"] not in exempt]
    # Decorations standing on their own (a sun, a sticker) count too: nothing should slide onto them.
    alone = [i for i, e in enumerate(skin["elements"]) if e["type"] in ("frame", "sticker") and e["name"] not in exempt
             and not any(overlap(rect(e), rect(skin["elements"][j])) for j in solid)]
    solid = sorted(solid + alone)
    together = {(i, j) for i in solid for j in solid if i < j
                and overlap(rect(skin["elements"][i]), rect(skin["elements"][j]))}
    for (W2, H2) in sizes_to_check(skin):
        shown = [e.get("visible", True) and not (e.get("hideBelowW") and W2 < e["hideBelowW"])
                 and not (e.get("hideBelowH") and H2 < e["hideBelowH"]) for e in skin["elements"]]
        at = [dict(placed(e, W, H, W2, H2), designedW=e["w"]) for e in skin["elements"]]
        els = [e for e, ok in zip(at, shown) if ok]
        label = "" if (W2, H2) == (W, H) else f"at {W2:g}×{H2:g}: "
        problems += [label + m for m in check(els, W2, H2, sid, skin, designed=(W2, H2) == (W, H))]
        # Resizing must not push apart-designed things on top of each other (a button under the
        # cover, a label over the clock...).
        for i in solid:
            for j in solid:
                if i < j and shown[i] and shown[j] and (i, j) not in together and overlap(rect(at[i]), rect(at[j])):
                    problems.append(f"{label}'{at[i]['name']}' runs into '{at[j]['name']}'")
    return list(dict.fromkeys(problems))


def check(els, CW, CH, sid, skin, designed):
    problems = []
    exempt = EXEMPT.get(sid, set())
    for e in els:
        x0, y0, x1, y1 = rect(e)
        if x0 < -0.5 or y0 < -0.5 or x1 > CW + 0.5 or y1 > CH + 0.5:
            problems.append(f"'{e['name']}' leaves the canvas")
    frames = [e for e in els if e["type"] == "frame" and e["name"] not in exempt]
    panel_el = max(frames, key=lambda e: e["w"] * e["h"], default=None)
    content = [e for e in els if e["type"] in CONTENT and e["name"] not in exempt]
    if panel_el and sid not in SCENES:
        panel = rect(panel_el)
        outer = min(panel[0], panel[1], CW - panel[2], CH - panel[3])
        fx = panel_el.get("fx") or {}
        if (fx.get("glow", 0) > 0 or fx.get("shadowY", 0) > 0) and outer < MIN_OUTER:
            problems.append(f"panel '{panel_el['name']}' has a glow but only {outer:g}px of room around it")
        for e in content:
            if sid in COMPACT_PAD:
                problems += edge_problems(e, panel_el, COMPACT_PAD[sid], COMPACT_PAD[sid])
            else:
                problems += edge_problems(e, panel_el)
        # Harmony: the content block should sit in the middle of the panel, top to bottom. Shapes
        # drawn inside the panel (a jelly around the art, a tape window…) count as content here.
        inside = lambda r: r[0] >= panel[0] and r[1] >= panel[1] and r[2] <= panel[2] and r[3] <= panel[3]
        # Background effects that are free to sit anywhere (rays, swells) don't count; a lava that
        # is the main picture does.
        block = [e for e in els if (e["type"] in CONTENT and (e["name"] not in exempt or e["type"] == "liquid"))
                 or (e["type"] == "frame" and e is not panel_el and e["name"] not in exempt)]
        # (what only shows on hover or for a moment when the song changes doesn't count)
        always = [rect(e) for e in block if e.get("show", "always") not in ("hover", "songchange") and inside(rect(e))]
        if always and sid not in NOT_CENTERED:
            top = min(r[1] for r in always) - panel[1]
            bottom = panel[3] - max(r[3] for r in always)
            shape = (panel_el.get("props") or {}).get("shape", "rect")
            if shape == "bubble":
                bottom -= max(4, min((panel_el.get("props") or {}).get("bump", 16), (panel[3] - panel[1]) / 3))
            if abs(top - bottom) > CENTER_SLACK:
                problems.append(f"content is off-center: {top:g}px above, {bottom:g}px below")
        # Volume sliders that open over the player must stay inside the panel.
        for e in els:
            pr = e.get("props") or {}
            if e["type"] != "volume" or pr.get("style", "pill") not in ("pill", "bubble"):
                continue
            d, n = pr.get("direction", "left"), pr.get("length", 110)
            gap = 6 if pr.get("style") == "bubble" else 0
            x0, y0, x1, y1 = rect(e)
            ext = {"left": (x0 - n - gap, y0, x1, y1), "right": (x0, y0, x1 + n + gap, y1),
                   "up": (x0, y0 - n - gap, x1, y1), "down": (x0, y0, x1, y1 + n + gap)}[d]
            if ext[0] < panel[0] + 8 or ext[1] < panel[1] + 8 or ext[2] > panel[2] - 8 or ext[3] > panel[3] - 8:
                problems.append(f"volume '{e['name']}' opens outside the panel ({d}, {n}px)")
    for e in els:
        pr = e.get("props") or {}
        if e["type"] == "text":
            size = pr.get("size", 16)
            if e["h"] < size * 1.25:
                problems.append(f"text '{e['name']}' is {e['h']:g}px tall for a {size}px font (glyphs get cut)")
            font = pr.get("font", "")
            if font not in BUNDLED_FONTS and not str(font).startswith("asset:"):
                problems.append(f"text '{e['name']}' uses '{font}', which is not bundled")
            if not designed and e["w"] < e.get("designedW", e["w"]) - 0.5 and e["w"] < size * 2.5 and pr.get("overflow", "marquee") != "elide":
                problems.append(f"text '{e['name']}' is only {e['w']:g}px wide (hide it below a width, or keep it wider)")
        if e["type"] == "lyrics":
            # The line being sung, and at least one smaller line on each side that shows any, as
            # LyricsElement lays them out (more lines fade out at the edges).
            size = pr.get("size", 18)
            other = max(1, size * pr.get("otherScale", 0.78))
            need = math.ceil(size * 1.4)
            around = min(1, pr.get("linesBefore", 1)) + min(1, pr.get("linesAfter", 1))
            need += around * (math.ceil(other * 1.4) + round(size * pr.get("lineSpacing", 0.35)))
            if e["h"] + 0.5 < need:
                problems.append(f"lyrics '{e['name']}' is {e['h']:g}px tall but its lines need {need}px")
            font = pr.get("font", "")
            if font not in BUNDLED_FONTS and not str(font).startswith("asset:"):
                problems.append(f"lyrics '{e['name']}' use '{font}', which is not bundled")
        if e["type"] == "progress" and pr.get("knob", True) and pr.get("style", "bar") in ("bar", "line", "glow", "wave"):
            knob = max(pr.get("thickness", 6) * 2.2, 10) * pr.get("knobSize", 1)
            if e["h"] + 0.5 < knob:
                problems.append(f"progress '{e['name']}' is {e['h']:g}px tall but its knob is {knob:.0f}px")
    controls = [e for e in els if e["type"] in ("button", "volume", "progress", "text", "lyrics") and e["name"] not in exempt]
    for i, a in enumerate(controls):
        for b in controls[i + 1:]:
            if a["type"] == "text" and b["type"] == "text":
                continue
            # A hover-only control may sit where an always-visible one hides on hover (and what
            # shows with lyrics where something else shows without).
            sa, sb = a.get("show", "always"), b.get("show", "always")
            if {sa, sb} in ({"hover", "nothover"}, {"lyrics", "nolyrics"}):
                continue
            if overlap(rect(a), rect(b)):
                problems.append(f"'{a['name']}' overlaps '{b['name']}'")
    return problems


def main():
    files = sys.argv[1:] or sorted(str(p) for p in Path(__file__).resolve().parent.parent.glob("skins/*.neco"))
    bad = 0
    for f in files:
        problems = lint(f)
        if problems:
            bad += 1
            print(f"{Path(f).stem}:")
            for p in problems:
                print(f"  - {p}")
    print(f"{len(files) - bad}/{len(files)} templates clean")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
