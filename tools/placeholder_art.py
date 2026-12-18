#!/usr/bin/env python3
"""Pictures a player's album art shows while there is no art (nothing playing, or a song without
a cover). templates.py embeds them as small SVGs, drawn in each template's own colors.

    python3 tools/placeholder_art.py <folder>    # writes every kind in sample colors, to look at

Every kind is drawn on a 100 × 100 square (400 px wide on its own, so a canvas that paints it at
its own size still has detail) and leaves its background transparent where the template's
placeholder color should show (the cover paints that color underneath).
"""
import base64
import os
import sys


def _rgb(c):
    """'#AARRGGBB' or '#RRGGBB' -> ('#rrggbb', opacity)."""
    c = c.lstrip("#")
    if len(c) == 8:
        return "#" + c[2:].lower(), round(int(c[:2], 16) / 255, 3)
    return "#" + c.lower(), 1.0


def _paint(attr, color):
    rgb, a = _rgb(color)
    return f'{attr}="{rgb}"' + (f' {attr}-opacity="{a}"' if a < 1 else "")


HEAD = ("M17 76 C13 70 14 62 18 57 L17.5 45.5 C17.4 44 18.6 43.4 19.6 44.3 L26.5 50.3 C29 49.6 32 49.6 34.6 50.3 L41.4 44.3 "
        "C42.4 43.4 43.6 44 43.5 45.5 L43.2 57 C46.6 61.6 47.3 69 44 75 C41.6 78.6 37 80 30.5 80 C24 80 19.6 79 17 76 Z")


def _cat(ink, cut):
    """The curled-up cat, drawn on the 100 × 100 square (about x 13–90, y 43–87)."""
    return f'''<path d="M27 73 C22 58 33 41 53 39 C72 37 86 49 85 63 C84 72 78 77 69 77 L34 77 C30 77 28 75.5 27 73 Z" {_paint("fill", ink)}/>
<path d="{HEAD}" {_paint("fill", cut)} {_paint("stroke", cut)} stroke-width="4.4" stroke-linejoin="round"/>
<path d="{HEAD}" {_paint("fill", ink)}/>
<path d="M84 64 C90 74 84 85 68 86 C55 86.8 44 85.6 36 83" fill="none" {_paint("stroke", ink)} stroke-width="7.5" stroke-linecap="round"/>
<g fill="none" {_paint("stroke", cut)} stroke-width="1.9" stroke-linecap="round">
<path d="M22.6 66.3 Q25.4 68.6 28.2 66.3"/>
<path d="M33.4 66.3 Q36.2 68.6 39 66.3"/>
</g>
<path d="M29.6 71 L31.4 71 L30.5 72.2 Z" {_paint("fill", cut)}/>'''


def neco(ink, bg, accent=None):
    """A cat curled up asleep: back rounded like a bun, head down on the left with its ears up, the
    tail wrapped around the front, two little z's. `bg` cuts the closed eyes and the line between
    head and body."""
    accent = accent or ink
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="400" height="400">
{_cat(ink, bg)}
<g {_paint("fill", accent)}>
<path d="M60 18 H69 L61.6 26.4 H69.4 V29 H58 L65.4 20.6 H60 Z" opacity="0.75"/>
<path d="M72 10 H78 L73 15.6 H78.4 V17.4 H70.8 L75.8 11.8 H72 Z" opacity="0.5"/>
</g>
</svg>'''


def vinyl(ink, bg, accent):
    """A record label: a colored disc with a printed rim, the sleeping cat as the label's logo
    above the spindle hole and a few lines of small print below it."""
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="400" height="400">
<circle cx="50" cy="50" r="49" {_paint("fill", accent)}/>
<circle cx="50" cy="50" r="44.5" fill="none" {_paint("stroke", ink)} stroke-width="1.2" stroke-opacity="0.55"/>
<g transform="translate(31.5 6) scale(0.4)">{_cat(ink, accent)}</g>
<rect x="28" y="62" width="18" height="3" rx="1.5" {_paint("fill", ink)} fill-opacity="0.6"/>
<rect x="54" y="62" width="18" height="3" rx="1.5" {_paint("fill", ink)} fill-opacity="0.6"/>
<rect x="36" y="69" width="28" height="3" rx="1.5" {_paint("fill", ink)} fill-opacity="0.45"/>
<rect x="42" y="76" width="16" height="3" rx="1.5" {_paint("fill", ink)} fill-opacity="0.3"/>
<circle cx="50" cy="50" r="4.6" {_paint("fill", bg)}/>
</svg>'''


def tape(ink, bg, accent):
    """A blank cassette label: ruled lines waiting for a handwritten title, a colored band below."""
    lines = "".join(f'<path d="M14 {y} H86"/>' for y in (30, 41, 52))
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="400" height="400">
<rect x="6" y="14" width="88" height="72" rx="5" {_paint("fill", bg)}/>
<g fill="none" {_paint("stroke", ink)} stroke-width="0.9" stroke-opacity="0.35">{lines}</g>
<rect x="6" y="60" width="88" height="10" {_paint("fill", accent)}/>
<path d="M18 37.4 C21 33 24 33.4 25.6 36.6 C27 39.4 29.4 39.2 31.4 35.6 M35 37 C37.4 34.4 40 34.6 42 37.2" fill="none" {_paint("stroke", ink)} stroke-width="1.6" stroke-linecap="round" stroke-opacity="0.75"/>
<text x="14" y="81" font-family="sans-serif" font-size="9" font-weight="700" {_paint("fill", ink)} fill-opacity="0.7">A</text>
<rect x="66" y="75" width="20" height="5" rx="2.5" fill="none" {_paint("stroke", ink)} stroke-width="0.9" stroke-opacity="0.5"/>
</svg>'''


def _mix(a, b, t):
    """Mixes two colors ('#AARRGGBB' or '#RRGGBB'): t = 0 is a, 1 is b. Returns '#rrggbb'."""
    a, b = _rgb(a)[0], _rgb(b)[0]
    return "#" + "".join("%02x" % round(int(a[i:i + 2], 16) * (1 - t) + int(b[i:i + 2], 16) * t) for i in (1, 3, 5))


def instant(ink, bg, accent):
    """An instant photo halfway through developing: a warm, milky emulsion where a soft scene (a
    bright sky, a low sun, a dark horizon) is only starting to come through, darker toward the
    edges, with the chemistry still pooled along the bottom."""
    milk = _mix(accent, "#fff6e6", 0.45)
    warm = _mix(accent, ink, 0.18)
    dusk = _mix(ink, accent, 0.35)
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="400" height="400">
<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
<stop offset="0" stop-color="{milk}"/>
<stop offset="0.52" stop-color="{warm}"/>
<stop offset="0.6" stop-color="{dusk}"/>
<stop offset="1" stop-color="{_mix(dusk, ink, 0.3)}"/>
</linearGradient>
<radialGradient id="sun" cx="0.5" cy="0.5" r="0.5">
<stop offset="0" stop-color="#fffaf0" stop-opacity="0.85"/>
<stop offset="0.45" stop-color="#fff3dc" stop-opacity="0.45"/>
<stop offset="1" stop-color="#fff3dc" stop-opacity="0"/>
</radialGradient>
<radialGradient id="veil" cx="0.45" cy="0.42" r="0.7">
<stop offset="0" stop-color="#fffaf2" stop-opacity="0.18"/>
<stop offset="0.6" stop-color="#fffaf2" stop-opacity="0.42"/>
<stop offset="1" stop-color="#fffaf2" stop-opacity="0.6"/>
</radialGradient>
<radialGradient id="vignette" cx="0.5" cy="0.48" r="0.72">
<stop offset="0.55" stop-color="{_rgb(ink)[0]}" stop-opacity="0"/>
<stop offset="1" stop-color="{_rgb(ink)[0]}" stop-opacity="0.42"/>
</radialGradient>
<linearGradient id="pool" x1="0" y1="0" x2="0" y2="1">
<stop offset="0" stop-color="{milk}" stop-opacity="0"/>
<stop offset="1" stop-color="{milk}" stop-opacity="0.75"/>
</linearGradient>
</defs>
<rect width="100" height="100" fill="url(#sky)"/>
<circle cx="64" cy="44" r="26" fill="url(#sun)"/>
<path d="M0 60 C14 55 24 57 36 54 C48 51 58 56 70 55 C82 54 92 57 100 56 V100 H0 Z" fill="{_rgb(ink)[0]}" fill-opacity="0.32"/>
<path d="M0 72 C20 66 40 70 60 66 C76 63 90 67 100 65 V100 H0 Z" fill="{_rgb(ink)[0]}" fill-opacity="0.22"/>
<rect width="100" height="100" fill="url(#veil)"/>
<rect width="100" height="100" fill="url(#vignette)"/>
<rect y="84" width="100" height="16" fill="url(#pool)"/>
</svg>'''


def dusk(ink, bg, accent):
    """A record sleeve's landscape: a sky fading down to the horizon, a big low sun cut by the
    hills, two ranges of hills in front, a few stars."""
    sky_top = _mix(ink, bg, 0.25)
    low = _mix(bg, accent, 0.55)
    near = _mix(ink, "#000000", 0.25)
    stars = "".join(f'<circle cx="{x}" cy="{y}" r="{r}"/>' for x, y, r in ((14, 14, 0.9), (30, 24, 0.6), (82, 12, 0.8), (70, 28, 0.5), (48, 9, 0.6)))
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="400" height="400">
<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
<stop offset="0" stop-color="{sky_top}"/>
<stop offset="0.7" stop-color="{low}"/>
</linearGradient>
<linearGradient id="sun" x1="0" y1="0" x2="0" y2="1">
<stop offset="0" stop-color="{_mix(accent, "#ffffff", 0.35)}"/>
<stop offset="1" stop-color="{_rgb(accent)[0]}"/>
</linearGradient>
</defs>
<rect width="100" height="100" fill="url(#sky)"/>
<g fill="#ffffff" fill-opacity="0.75">{stars}</g>
<circle cx="58" cy="62" r="22" fill="url(#sun)"/>
<path d="M0 66 C14 58 26 60 38 66 C50 72 62 62 76 60 C86 59 94 62 100 64 V100 H0 Z" fill="{_mix(ink, bg, 0.45)}"/>
<path d="M0 80 C18 72 34 74 52 80 C66 85 82 76 100 78 V100 H0 Z" fill="{near}"/>
</svg>'''


def scope(ink, bg, accent):
    """A screen with a fine grid and a glowing trace running across it, corner marks like a
    viewfinder: something waiting for a signal."""
    grid = "".join(f'<path d="M{v} 0 V100 M0 {v} H100"/>' for v in range(10, 100, 10))
    trace = "M4 50 C12 50 14 34 22 34 C30 34 30 66 38 66 C46 66 46 28 54 28 C62 28 62 72 70 72 C78 72 78 44 86 44 C92 44 94 50 96 50"
    corners = "M8 18 V8 H18 M82 8 H92 V18 M92 82 V92 H82 M18 92 H8 V82"
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="400" height="400">
<g fill="none" {_paint("stroke", accent)} stroke-width="0.5" stroke-opacity="0.35">{grid}</g>
<path d="M0 50 H100 M50 0 V100" fill="none" {_paint("stroke", accent)} stroke-width="0.8" stroke-opacity="0.5"/>
<path d="{trace}" fill="none" {_paint("stroke", ink)} stroke-width="7" stroke-opacity="0.18" stroke-linecap="round"/>
<path d="{trace}" fill="none" {_paint("stroke", ink)} stroke-width="3.2" stroke-opacity="0.35" stroke-linecap="round"/>
<path d="{trace}" fill="none" stroke="#ffffff" stroke-width="1.3" stroke-linecap="round"/>
<path d="{corners}" fill="none" {_paint("stroke", ink)} stroke-width="2.2"/>
</svg>'''


def disc(ink, bg, accent):
    """The shiny side of a CD: fine rings, a rainbow sheen sweeping across, a bright glint, and
    the clear ring around the middle."""
    rings = "".join(f'<circle cx="50" cy="50" r="{r}"/>' for r in range(24, 50, 3))
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="400" height="400">
<defs>
<linearGradient id="sheen" x1="0" y1="0" x2="1" y2="1">
<stop offset="0" stop-color="#ff8fd8"/>
<stop offset="0.3" stop-color="#ffe98a"/>
<stop offset="0.5" stop-color="#8affe4"/>
<stop offset="0.7" stop-color="#8ab8ff"/>
<stop offset="1" stop-color="#d68aff"/>
</linearGradient>
</defs>
<circle cx="50" cy="50" r="50" {_paint("fill", bg)}/>
<circle cx="50" cy="50" r="50" fill="url(#sheen)" fill-opacity="0.85"/>
<g fill="none" {_paint("stroke", ink)} stroke-width="0.35" stroke-opacity="0.35">{rings}</g>
<path d="M50 50 L18 4 A50 50 0 0 1 40 1 Z" fill="#ffffff" fill-opacity="0.55"/>
<path d="M50 50 L82 96 A50 50 0 0 1 60 99 Z" fill="#ffffff" fill-opacity="0.35"/>
<circle cx="50" cy="50" r="21" fill="#ffffff" fill-opacity="0.35"/>
<circle cx="50" cy="50" r="21" fill="none" {_paint("stroke", ink)} stroke-width="0.6" stroke-opacity="0.45"/>
<circle cx="50" cy="50" r="15" fill="none" {_paint("stroke", accent)} stroke-width="0.8" stroke-opacity="0.6"/>
</svg>'''


def wax(ink, bg, accent):
    """Warm wax lit from below: a glow, one big soft blob rising and a smaller one breaking away."""
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="400" height="400">
<defs>
<radialGradient id="glow" cx="0.5" cy="0.85" r="0.85">
<stop offset="0" stop-color="{_mix(accent, "#ffffff", 0.3)}"/>
<stop offset="0.55" stop-color="{_rgb(bg)[0]}"/>
<stop offset="1" stop-color="{_rgb(ink)[0]}"/>
</radialGradient>
<radialGradient id="blob" cx="0.4" cy="0.3" r="0.7">
<stop offset="0" stop-color="{_mix(accent, "#ffffff", 0.5)}"/>
<stop offset="1" stop-color="{_rgb(accent)[0]}" stop-opacity="0.85"/>
</radialGradient>
</defs>
<rect width="100" height="100" fill="url(#glow)"/>
<path d="M30 74 C22 62 26 40 44 36 C60 32 70 44 66 58 C63 68 54 70 52 78 C50 86 36 84 30 74 Z" fill="url(#blob)"/>
<ellipse cx="68" cy="22" rx="9" ry="10.5" fill="url(#blob)"/>
</svg>'''


def poster(ink, bg, accent):
    """A poster in the Swiss manner: a big circle pushed off the edge, a heavy bar across, a small
    square and a hairline to measure them by."""
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="400" height="400">
<circle cx="68" cy="36" r="34" {_paint("fill", accent)}/>
<rect x="-10" y="58" width="120" height="14" {_paint("fill", ink)} transform="rotate(-18 50 65)"/>
<rect x="12" y="12" width="14" height="14" {_paint("fill", ink)}/>
<path d="M12 88 H88" fill="none" {_paint("stroke", ink)} stroke-width="1"/>
<circle cx="88" cy="88" r="3" {_paint("fill", ink)}/>
</svg>'''


def sparkle(ink, bg, accent):
    """The sleeping cat on a shiny background, with sparkles and glitter dots round it, like a
    profile picture someone decorated."""
    def star(x, y, s):
        k = s * 0.16
        return (f'<path d="M{x} {y - s} C{x + k} {y - k} {x + k} {y - k} {x + s} {y} C{x + k} {y + k} {x + k} {y + k} {x} {y + s} '
                f'C{x - k} {y + k} {x - k} {y + k} {x - s} {y} C{x - k} {y - k} {x - k} {y - k} {x} {y - s} Z"/>')
    stars = "".join(star(*a) for a in ((24, 24, 9), (80, 20, 6), (88, 50, 4), (14, 50, 4)))
    dots = "".join(f'<circle cx="{x}" cy="{y}" r="1.4"/>' for x, y in ((40, 14), (62, 12), (8, 34), (94, 34), (50, 26)))
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="400" height="400">
<defs>
<radialGradient id="shine" cx="0.5" cy="0.35" r="0.75">
<stop offset="0" stop-color="{_mix(bg, "#ffffff", 0.28)}"/>
<stop offset="1" stop-color="{_rgb(bg)[0]}"/>
</radialGradient>
</defs>
<rect width="100" height="100" fill="url(#shine)"/>
<g transform="translate(4 2)">{_cat(ink, _mix(bg, "#ffffff", 0.12))}</g>
<g {_paint("fill", accent)}>{stars}</g>
<g fill="#ffffff" fill-opacity="0.85">{dots}</g>
</svg>'''


def pixel(ink, bg, accent=None):
    """A chunky 8-bit eighth note on a 12 × 12 grid, crisp at any size."""
    rows = ["....###.....",
            "....####....",
            "....#.###...",
            "....#...##..",
            "....#....#..",
            "....#.......",
            "....#.......",
            "..###.......",
            ".####.......",
            ".####.......",
            "..##........"]
    cells = "".join(f'<rect x="{14 + x * 6}" y="{17 + y * 6}" width="6.05" height="6.05"/>'
                    for y, r in enumerate(rows) for x, ch in enumerate(r) if ch == "#")
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="400" height="400" shape-rendering="crispEdges">
<g {_paint("fill", ink)}>{cells}</g>
</svg>'''


KINDS = {"neco": neco, "vinyl": vinyl, "tape": tape, "instant": instant, "pixel": pixel, "dusk": dusk, "scope": scope, "disc": disc,
         "wax": wax, "poster": poster, "sparkle": sparkle}


def svg(kind, ink, bg, accent=None):
    return KINDS[kind](ink, bg, accent or ink)


def data_uri(kind, ink, bg, accent=None):
    return "data:image/svg+xml;base64," + base64.b64encode(svg(kind, ink, bg, accent).encode()).decode()


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(out, exist_ok=True)
    for k in KINDS:
        with open(os.path.join(out, k + ".svg"), "w") as f:
            body = svg(k, "#ff5b4167", "#ffffe4f1", "#ffff8fc7")
            # a square of the placeholder color underneath, as the cover paints it
            f.write(body.replace(">\n", '>\n<rect width="100" height="100" fill="#ffd0e6"/>\n', 1))
        print("wrote", os.path.join(out, k + ".svg"))
