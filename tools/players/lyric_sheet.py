"""A songwriter's typed page. A highlighter follows the words as they are sung, and the song itself
on the typed line at the foot. Everything is typed in one size, as on a typewriter,
which makes bold by striking twice, a hair apart ("raised")."""
from .kit import *

W, H = 390, 264
X, PITCH, CHARS = 50, 9.0, 34             # the left margin, and how wide a typed letter is
WIDE = CHARS * PITCH
TYPE = dict(font="Courier Prime", size=15)
INK, YELLOW, RED, CLEAR = "#ff1c1a18", "#e6ffe535", "#d9b8342c", "#00000000"
FOOT, DASHES = 226, 22                    # the last line: the dashes, then the time
RUN = DASHES * PITCH


def stroke(name, x, w, show, **p):
    return progress(name, x, FOOT - 1, w, 18, style="bar", thickness=10, ends="square", color=YELLOW, color2=YELLOW,
                    track=CLEAR, show=show, **p)


def key(name, y, size, action, src):
    return button(name, 28 - size / 2, y - size / 2, size, size, action, style="plain", image="asset:" + src,
                  imageOn="asset:pause" if action == "playpause" else "", iconScale=1, show="hover", hover="none",
                  press="squish", ripple=False)


PLAYER = player(
    "lyric-sheet", "Lyric sheet", "A typed page of lyrics; a highlighter follows the words as they are sung.",
    ["lyrics"], W, H, [
        picture("Page", 0, 0, W, H, "page"),
        text("Artist", X, 19, WIDE, 18, "{artist}", weight=400, color=INK, overflow="elide", transition="fade", **TYPE),
        text("Title", X, 38, WIDE, 40, "{title}", weight=400, color=INK, outline="raised", outlineColor=INK, overflow="fit",
             minSize=15, valign="top", transition="fade", show="lyrics", **TYPE),
        text("Title without lyrics", X, 46, WIDE, 132, "{title}", font="Courier Prime", size=36, minSize=18, weight=400,
             color=INK, overflow="fit", valign="top", transition="fade", show="nolyrics"),
        text("Album", X, 194, WIDE, 18, "{album}", weight=400, color=INK, overflow="elide", show="nolyrics", **TYPE),
        lyrics("Words", X, 81, WIDE + 4, 138, weight=400, color=INK, otherColor=INK, pastColor=INK, otherScale=1, align="left",
               linesBefore=2, linesAfter=4, focus="upper", highlight="auto", highlightStyle="marker", karaokeColor=YELLOW,
               sweepSoftness=0, lineSpacing=0.3, distanceDim=0, fadeEdges=True, stagger=False, overflow="wrap",
               show="lyrics", **TYPE),
        stroke("Highlighter", X - 2, RUN + 4, "nothover", knob=False),
        stroke("Highlighter and handle", X - 7, RUN + 14, "hover", knob=True, knobSize=0.32, knobColor=INK),
        text("Dashes", X, FOOT, RUN + 4, 18, "-" * DASHES, weight=400, color=INK, overflow="clip", **TYPE),
        text("Time", X + WIDE - 100, FOOT, 100, 18, "{position} / {duration}", weight=400, color=INK, align="right", overflow="fit",
             minSize=9, **TYPE),
        frame("Stamp, its border", 284, 20, 76, 27, shape="rounded", radius=3, fillType="none", strokeType="solid", stroke=RED, strokeWidth=2,
              rotation=-5, show="paused"),
        text("Stamp, paused", 287, 21, 70, 25, "{status}", font="Libre Franklin", size=15, weight=800, spacing=1.5, uppercase=True, color=RED,
             align="center", overflow="fit", minSize=9, rotation=-5, show="paused"),
        picture("Ribbon", 40, 14, 326, 236, "ribbon", fit="tile", tileHeight=128),
        key("Previous", 97, 32, "previous", "previous"),
        key("Play / pause", 129, 32, "playpause", "play"),
        key("Next", 161, 32, "next", "next"),
    ], window=dict(WHOLE, songChange="none", clickEffect="none"), sample=1)
