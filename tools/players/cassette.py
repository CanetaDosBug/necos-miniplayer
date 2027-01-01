"""A cassette recorded at home: the title is written on its label, and the tape really winds from one reel
to the other as the song plays."""
from .kit import *

PEN, PRINT = "#ff26337a", "#ffe4dfd2"      # a blue ballpoint; what is printed on the shell
HAND = dict(font="Neco Hand", color=PEN, overflow="fit", transition="none")
W, H = 386, 247
LEFT_HUB, RIGHT_HUB, AXIS = 115.8, 271.6, 115.2
FULL, EMPTY = 86.0, 42.5   # radius of a full reel and of one with only its hub


def reel(name, cx, size, r):
    return picture(name, cx - r, AXIS - r, 2 * r, 2 * r, "tape", fit="stretch", follow={"source": "position", "size": size})


def hub(name, cx, angle):
    return picture(name, cx - 43, AXIS - 43, 86, 86, "hub", fit="stretch", rotation=angle,
                   anim={"type": "spin", "speed": 0.75, "when": "music", "reverse": True})


PLAYER = player(
    "cassette", "Cassette", "The song is written on the label by hand, and the tape winds from one reel to the other as it plays.", ["hifi"], W, H, [
        picture("Window", 0, 0, W, H, "window", fit="stretch"),
        reel("Tape left to play", LEFT_HUB, EMPTY / FULL, FULL),
        reel("Tape played", RIGHT_HUB, FULL / EMPTY, EMPTY),
        hub("Left hub", LEFT_HUB, 20),
        hub("Right hub", RIGHT_HUB, -35),
        picture("Shell", 0, 0, W, H, "shell", fit="stretch"),
        text("Title", 68, 12.5, 252, 32, "{title}", size=24, minSize=16, rotation=-.4, **HAND),
        text("Artist", 69, 36.5, 250, 26, "{artist}", size=17, minSize=15, rotation=.2, **HAND),
        progress("Tape path", 29, 166, 328, 12, style="line", color=PRINT, color2=PRINT, track="#40e4dfd2", thickness=2, knob=False),
        text("Position", 29, 178, 46, 18, "{position}", font="Libre Franklin", size=12, weight="600", color=PRINT, tabular=True),
        text("Length", 311, 178, 46, 18, "{duration}", font="Libre Franklin", size=12, weight="600", color=PRINT, align="right", tabular=True),
        *transport(135, 196, PRINT, size=36, gap=4, icon=.56),
    ], window=WHOLE, sample=3)
