"""A 32-column page. The outermost columns are the blank margins."""
from .kit import *

W, H = 384, 264
BLACK, BLUE, RED, GREEN = "#ff000000", "#ff0000ff", "#ffff0000", "#ff00ff00"
YELLOW, CYAN, WHITE, CLEAR = "#ffffff00", "#ff00ffff", "#ffffffff", "#00000000"


def block(name, x, y, w, h, color, **p):
    return frame(name, x, y, w, h, shape="rect", radius=0, fillType="solid", fill=color, strokeType="none", **p)


def row(name, col, cells, cy, value, color, size=20, height=24, **p):
    return text(name, col * 12, cy - height / 2, cells * 12, height, value, font="Bedstead",
                size=size, transition="none", color=color, **p)


def fast(name, col, cells, color, action):
    return [block(name + " key", col * 12, 222, cells * 12, 28, color, click=action),
            row(name, col, cells, 236, name, BLACK, height=36, align="center", click=action)]


PLAYER = player(
    "teletext", "Teletext", "Page 100 shows the cover in mosaic blocks and the words as they are sung.", ["screens"], W, H, [
        frame("Screen", 0, 0, W, H, radius=10, fillType="solid", fill=BLACK, strokeType="none"),
        row("Page", 1, 4, 18, "P100", GREEN),
        row("Date", 6, 19, 18, "{weekday} {date}", WHITE, align="center"),
        row("Clock", 26, 5, 18, "{hour}:{minute}", YELLOW, align="right", tabular=True),
        block("Headline", 6, 30, 372, 44, BLUE),
        row("Title", 1, 30, 52, "{title}", YELLOW, size=40, height=46),
        cover("Mosaic", 12, 78, 84, 80, shape="rounded", radius=0, transition="none", placeholder=BLUE,
              placeholderImage="asset:record", look="mosaic", cell=6, click="playpause"),
        row("Artist", 9, 22, 88, "{artist}", CYAN),
        row("Album", 9, 22, 108, "{album}", WHITE),
        row("Time", 9, 14, 142, "{position} / {duration}", YELLOW, tabular=True),
        row("Status", 23, 8, 142, "{status}", GREEN, align="right"),
        lyrics("Lyrics", 12, 178, 360, 56, linesBefore=0, linesAfter=1, font="Bedstead", size=20, weight="400",
               otherScale=1, plainLyrics="hide", distanceDim=0, focus="upper", overflow="elide", align="left", color=WHITE, otherColor=CYAN, karaokeColor=YELLOW, highlight="none",
               transition="none", lineSpacing=0, scroll="instant", scrollTime=0, stagger=False, fadeEdges=False, gapIndicator="none"),
        block("Row gap", 12, 158, 360, 20, BLACK),
        picture("Mosaic rule", 12, 164, 360, 12, "strip", pixelated=True, fit="stretch"),
        block("Position", 12, 164, 12, 12, WHITE, follow={"source": "position", "x": 348}),
        progress("Seek", 18, 160, 348, 20, knob=False, track=CLEAR, color=CLEAR, color2=CLEAR),
        fast("Previous", 1, 10, RED, "previous"),
        block("Play key", 132, 222, 96, 28, GREEN, click="playpause"),
        row("Play", 11, 8, 236, "Play", BLACK, height=36, align="center", click="playpause", show="paused"),
        row("Pause", 11, 8, 236, "Pause", BLACK, height=36, align="center", click="playpause", show="playing"),
        fast("Next", 19, 6, YELLOW, "next"),
        fast("Like", 25, 6, CYAN, "like"),
    ], window=WHOLE, sample=7)
