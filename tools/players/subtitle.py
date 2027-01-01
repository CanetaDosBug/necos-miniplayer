"""One subtitle cue at a time. The controls have their own space above it."""
from .kit import MIDDLE, WIDE, frame, free, lyrics, player, progress, text, transport

W, H = 388, 76
YELLOW = "#ffffee98"
CAPTION = dict(font="Libre Franklin", size=18, weight="600", color=YELLOW, align="center",
               transition="none", pin=WIDE,
               fx=dict(outlineWidth=2, glowColor="#ff000000", shadowX=0, shadowY=1, blur=4, glow=.5))
OVER = dict(show="hover", pin=MIDDLE)

PLAYER = player(
    "subtitle", "Subtitle", "The words appear as film subtitles, with the title and artist when there are no lyrics.",
    ["lyrics"], W, H, [
        lyrics("Subtitle", 8, 32, 372, 44, linesBefore=0, linesAfter=0, overflow="wrap", show="lyrics",
               highlight="none", gapIndicator="none", scroll="instant", scrollTime=0, stagger=False,
               fadeEdges=False, plainLyrics="static", otherColor=YELLOW, lineSpacing=0, **CAPTION),
        text("Title", 8, 32, 372, 22, "{title}", overflow="elide", show="nolyrics", **CAPTION),
        text("Artist", 8, 54, 372, 22, "{artist}", overflow="elide", show="nolyrics", **CAPTION),
        text("Paused", 8, 8, 372, 22, "II", spacing=2, show="pausedrest", **CAPTION),
        frame("Control plate", 82, 0, 224, 30, radius=4, fillType="solid", fill="#e0191919", strokeType="none", **OVER),
        transport(86, 0, YELLOW, size=32, play_icon=.57, ripple=False, **OVER),
        progress("Seek", 190, 0, 104, 32, thickness=3, ends="square", knob=False,
                 color=YELLOW, color2=YELLOW, track="#ff77756c", **OVER),
    ], window=dict(free(240, H, 900, H), songChange="none", clickEffect="none"), sample=1)
