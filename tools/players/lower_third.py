"""A broadcast lower third. Hard cuts for both the picture and the type."""
from .kit import LEFT, RIGHT, WIDE, cover, frame, free, player, progress, text, transport

W, H = 388, 84
WHITE = "#ffffffff"
STRIP = dict(shape="rect", radius=0, fillType="solid", strokeType="none", pin=WIDE)
TITLE = dict(font="League Gothic", size=38, weight=700, color="#ff14161a", transition="none", pin=WIDE)
ARTIST = dict(font="Libre Franklin", size=16, weight="600", color=WHITE, transition="none", pin=WIDE)


def bar(name, x):
    return frame(name, x, 61, 4, 12, show="pausedrest", fill=WHITE, **dict(STRIP, pin=RIGHT))


PLAYER = player(
    "lower-third", "Lower third", "The caption television puts under a guest, with the artist on a strip in the album's color.", ["stream"], W, H, [
        frame("Headline", H, 0, W - H, 50, fill="#fff7f7f5", **STRIP),
        frame("Artist strip", H, 50, W - H, 34, fill="auto:main", **STRIP),
        frame("Shade", H, 50, W - H, 34, fill="#90000000", **STRIP),
        cover("Cover", 0, 0, H, H, radius=0, transition="none", placeholderImage="asset:test", pin=LEFT),
        text("Title", 97, 0, 277, 46, "{title}", overflow="fit", minSize=17, lineHeight=.95, **TITLE),
        text("Artist", 98, 50, 252, 34, "{artist}", overflow="elide", show="nothover", **ARTIST),
        bar("Paused", 362), bar("Paused, second bar", 370),
        text("Artist, mouse over", 98, 50, 175, 34, "{artist}", show="hover", **ARTIST),
        progress("Seek", H, 39, W - H, 11, thickness=3, edge="bottom", ends="square", color="#ff14161a",
                 color2="#ff14161a", track="#ffb8bbc0", knob=False, pin=WIDE, show="hover"),
        transport(284.5, 50, WHITE, size=34, icon=.54, play_icon=.6, pin=RIGHT, show="hover", ripple=False),
    ], window=dict(free(300, H, 760, H), songChange="none", clickEffect="none"), sample=5)
