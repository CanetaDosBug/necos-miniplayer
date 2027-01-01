"""The front page. The headline is as large as the title lets it be; the thick rule under the name of
the paper is the seek bar; with lyrics on, they run as the article under a smaller headline."""
from .kit import *

W, H = 390, 258
X, Y = 8, 6                              # the page on the canvas (372 × 240)
LEFT, RIGHT, WIDE = X + 16, X + 356, 340
TOP, PHOTO = Y + 77, 118                 # where the story begins, the side of its photograph
COL = LEFT + PHOTO + 20                  # the column beside it
COLW = RIGHT - COL
FOOT = TOP + PHOTO + 3                   # caption and byline, down to the margin
INK, FADED, CLEAR = "#ff25221e", "#8c25221e", "#00000000"
SERIF, HEAD = "Libre Caslon Text", "Noto Serif Display"


def rule(name, x, y, w, h, color=INK):
    return frame(name, x, y, w, h, shape="rect", radius=0, fillType="solid", fill=color, strokeType="none")


def thick(name, x, w, show, **p):
    return progress(name, x, Y + 37, w, 16, style="bar", thickness=4, color=INK, color2=INK, track=CLEAR, show=show, **p)


def headline(name, h, size, show, **p):
    return text(name, COL, TOP - 5, COLW, h, "{title}", font=HEAD, weight=700, size=size, color=INK, overflow="fit", lineHeight=0.86,
                valign="top", transition="fade", show=show, **p)


def byline(name, y, show):
    return text(name, COL, y, COLW, 18, "{artist}", font=SERIF, weight=600, size=13, color=INK, overflow="fit", minSize=13,
                transition="fade", show=show)


def key(name, x, size, action, scale):
    return button(name, x, FOOT + 13 - size / 2, size, size, action, style="plain", color=INK, iconScale=scale,
                  show="hover", hover="none", press="squish", ripple=False)


PLAYER = player(
    "review", "The Review", "A front page with the song as the headline and the lyrics as the article.", ["paper"], W, H, [
        picture("Page", 0, 0, W, H, "page"),
        text("Name of the paper", LEFT, Y + 4, WIDE, 38, "{player}", font="Chomsky", size=32, minSize=16, color=INK,
             overflow="fit", align="center"),
        rule("Double rule, above", LEFT, Y + 43, WIDE, 0.8),
        rule("Double rule, below", LEFT, Y + 46.2, WIDE, 0.8),
        thick("Rule filling up", LEFT, WIDE, "nothover", knob=False),
        thick("Rule and handle", LEFT - 5, WIDE + 10, "hover", knob=True, knobColor=INK),
        text("Date", LEFT, Y + 50, 122, 17, "{weekday}, {date}", font=SERIF, size=12, color=INK),
        text("Time", RIGHT - 110, Y + 50, 110, 17, "{position} / {duration}", font=SERIF, size=12, color=INK, align="right", tabular=False),
        text("Paused", LEFT + 125, Y + 50, WIDE - 250, 17, "{status}", font=SERIF, italic=True, size=12, color=INK, align="center", show="paused"),
        rule("Rule under the date", LEFT, Y + 69, WIDE, 0.8),
        cover("Photograph", LEFT, TOP, PHOTO, PHOTO, radius=0, look="halftone", ink=INK, paper=CLEAR, cell=2.2, angle=45,
              contrast=1.25, placeholderImage="asset:violin", transition="fade", borderWidth=0.8, borderColor=FADED),
        rule("Column rule", LEFT + PHOTO + 10, TOP, 0.8, H - 18 - TOP, FADED),
        text("Album", LEFT, FOOT, PHOTO, 29, "{album}", font=SERIF, size=12, italic=True, color=INK, overflow="wrap",
             valign="top", lineHeight=0.95, show="nothover"),
        key("Previous", LEFT - 6, 34, "previous", 0.6),
        key("Play / pause", LEFT + PHOTO / 2 - 20, 40, "playpause", 0.66),
        key("Next", LEFT + PHOTO - 28, 34, "next", 0.6),
        headline("Headline", PHOTO + 4, 104, "nolyrics", minSize=23),
        byline("Byline", FOOT - 1, "nolyrics"),
        headline("Headline over the article", 55, 47, "lyrics", minSize=20),
        byline("Byline over the article", TOP + 50, "lyrics"),
        # (the line above the one being sung is there, unseen: it keeps that one clear of the soft edge)
        lyrics("Article", COL, TOP + 51, COLW, H - 18 - TOP - 51, font=SERIF, size=13, weight=400, color=INK,
               otherColor="#bd25221e", show="lyrics", pastColor=CLEAR, otherScale=1, align="left", linesBefore=1, linesAfter=3,
               focus="upper", highlight="none", lineSpacing=0.15, distanceDim=0, fadeEdges=True, overflow="wrap"),
        picture("Worn ink", X, Y + 2, 372, 236, "wear", fit="tile", tileHeight=128),
    ], window=dict(WHOLE, songChange="none", clickEffect="none"), sample=1)
