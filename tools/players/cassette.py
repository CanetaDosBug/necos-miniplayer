"""A clear cassette: the tape really winds from one reel to the other as the song plays."""
from .kit import *

INK = "#ffe9c987"          # the yellow the maker printed on the original
W, H = 386, 247
LEFT_HUB, RIGHT_HUB, AXIS = 115.8, 271.6, 115.2
FULL, EMPTY = 86.0, 42.5   # radius of a full reel and of one with only its hub


def reel(name, cx, size, r):
    return picture(name, cx - r, AXIS - r, 2 * r, 2 * r, "tape", fit="stretch", follow={"source": "position", "size": size})


def hub(name, cx, angle):
    return picture(name, cx - 43, AXIS - 43, 86, 86, "hub", fit="stretch", rotation=angle,
                   anim={"type": "spin", "speed": 0.75, "when": "music", "reverse": True})


PLAYER = player(
    "cassette", "Cassette", "The tape winds from one reel to the other as the song plays.", ["hifi"], W, H, [
        picture("Window", 0, 0, W, H, "window", fit="stretch"),
        reel("Tape left to play", LEFT_HUB, EMPTY / FULL, FULL),
        reel("Tape played", RIGHT_HUB, FULL / EMPTY, EMPTY),
        hub("Left hub", LEFT_HUB, 20),
        hub("Right hub", RIGHT_HUB, -35),
        picture("Shell", 0, 0, W, H, "shell", fit="stretch"),
        frame("Label", 62, 50, 262, 23, shape="rect", radius=2, fillType="solid", fill="#ff2d2d2d", strokeType="none"),
        text("Title", 66, 50, 254, 23, "{title}", font="Libre Franklin", size=16, weight="800", italic=True, color=INK, align="center"),
        text("Artist", 100, 157, 186, 18, "{artist}", size=13, weight="500", color=INK, align="center", overflow="fit", minSize=13),
        text("Position", 18, 14, 46, 18, "{position}", size=13, weight="600", color=INK, tabular=True),
        text("Length", 322, 14, 46, 18, "{duration}", size=13, weight="600", color=INK, align="right", tabular=True),
        progress("Tape path", 92, 180, 202, 12, style="line", color=INK, color2=INK, track="#40e9c987", thickness=2, knob=False),
        *transport(145, 200, INK, size=32, icon=.62),
    ], window=WHOLE, sample=3)
