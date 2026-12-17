#!/usr/bin/env python3
"""Pictures a player's album art shows while there is no art (nothing playing, or a song without
a cover). templates.py embeds them as small SVGs, drawn in each template's own colors.

    python3 tools/placeholder_art.py <folder>    # writes every kind in sample colors, to look at

Every kind is drawn on a 100 × 100 square and leaves its background transparent where the
template's placeholder color should show (the cover paints that color underneath).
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
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
{_cat(ink, bg)}
<g {_paint("fill", accent)}>
<path d="M60 18 H69 L61.6 26.4 H69.4 V29 H58 L65.4 20.6 H60 Z" opacity="0.75"/>
<path d="M72 10 H78 L73 15.6 H78.4 V17.4 H70.8 L75.8 11.8 H72 Z" opacity="0.5"/>
</g>
</svg>'''


def vinyl(ink, bg, accent):
    """A record label: a colored disc with a printed rim, the sleeping cat as the label's logo
    above the spindle hole and a few lines of small print below it."""
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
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
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
<rect x="6" y="14" width="88" height="72" rx="5" {_paint("fill", bg)}/>
<g fill="none" {_paint("stroke", ink)} stroke-width="0.9" stroke-opacity="0.35">{lines}</g>
<rect x="6" y="60" width="88" height="10" {_paint("fill", accent)}/>
<path d="M18 37.4 C21 33 24 33.4 25.6 36.6 C27 39.4 29.4 39.2 31.4 35.6 M35 37 C37.4 34.4 40 34.6 42 37.2" fill="none" {_paint("stroke", ink)} stroke-width="1.6" stroke-linecap="round" stroke-opacity="0.75"/>
<text x="14" y="81" font-family="sans-serif" font-size="9" font-weight="700" {_paint("fill", ink)} fill-opacity="0.7">A</text>
<rect x="66" y="75" width="20" height="5" rx="2.5" fill="none" {_paint("stroke", ink)} stroke-width="0.9" stroke-opacity="0.5"/>
</svg>'''


def instant(ink, bg, accent):
    """An instant photo still developing: a dim, uneven wash with a lighter patch coming through."""
    a, aa = _rgb(accent)
    i, ia = _rgb(ink)
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
<defs>
<radialGradient id="dev" cx="0.62" cy="0.38" r="0.75">
<stop offset="0" stop-color="{a}" stop-opacity="{aa}"/>
<stop offset="0.55" stop-color="{a}" stop-opacity="{round(aa * 0.35, 3)}"/>
<stop offset="1" stop-color="{i}" stop-opacity="{round(ia * 0.55, 3)}"/>
</radialGradient>
</defs>
<rect width="100" height="100" fill="url(#dev)"/>
<ellipse cx="34" cy="70" rx="30" ry="18" {_paint("fill", ink)} fill-opacity="0.12"/>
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
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" shape-rendering="crispEdges">
<g {_paint("fill", ink)}>{cells}</g>
</svg>'''


KINDS = {"neco": neco, "vinyl": vinyl, "tape": tape, "instant": instant, "pixel": pixel}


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
