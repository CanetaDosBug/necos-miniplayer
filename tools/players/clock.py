"""The clock keeps time even with the player stopped."""
from .kit import WHOLE, frame, picture, player, progress, text, transport

W, H = 300, 184
INK = "#ff242320"


def digits(name, x, token):
    return text(name, x - 60, 0, 120, 141, token, font="League Gothic", size=122, weight=700, color="#fffaf9f2",
                tabular=True, align="center", overflow="shrink", transition="flip", transitionTime=290)


def plate(over):
    label = ", mouse over" if over else ""
    p = dict(font="Libre Franklin", transition="none", show="hover" if over else "nothover")
    w = 155 if over else 260
    return [
        text("Title" + label, 20, 135, w, 20, "{title}", size=15, weight="600", color=INK, **p),
        text("Artist" + label, 20, 154, w, 16, "{artist}", size=12, weight="500", color="#ff514f47", overflow="elide", **p),
    ]


def bar(name, x):
    return frame(name, x, 21, 3, 9, shape="rect", radius=0, fillType="solid", fill="#fffaf9f2", strokeType="none", show="paused")


PLAYER = player(
    "clock", "Flip clock", "A flip clock for the desk, with the song on the plate below the hour.", ["everyday"], W, H, [
        picture("Housing", 0, 0, W, H, "housing", fit="stretch"),
        digits("Hours", 82, "{hour}"),
        text("AM or PM", 24, 19, 16, 14, "{ampm}", font="Libre Franklin", size=11, weight="600",
             color="#fffaf9f2", overflow="shrink", transition="none"),
        bar("Paused", 267), bar("Paused, second bar", 273),
        digits("Minutes", 218, "{minute}"),
        picture("Hinges", 0, 0, W, H, "hinges", fit="stretch"),
        plate(False), plate(True),
        transport(181, 135, INK, size=34, play=36, icon=.46, play_icon=.52, show="hover", hover="none", ripple=False),
        progress("Seek", 18, 114, 264, 15, thickness=3, edge="bottom", ends="square", color="#fff9f7ed",
                 color2="#fff9f7ed", track="#ff66635e", knob=False, show="hover"),
    ], window=dict(WHOLE, songChange="none", clickEffect="none"), sample=2)
