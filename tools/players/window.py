"""A bitmap transport window, with a thumb that points to the trackbar scale."""
from .kit import *

W, H = 352, 202
MONO, DIGITS = "Departure Mono", "DSEG7 Classic"
GREEN, DIM, CLEAR = "#ff66ff66", "#ff64cb79", "#00000000"


def key(name, x, action, src=None, y=163, **p):
    src = "asset:" + (src or action)
    return button(name, x, y, 32, 32, action, image=src, imageDown=src + "-down", pixelated=True, iconScale=1,
                  style="plain", press="none", hover="none", ripple=False, **p)


PLAYER = player(
    "window", "Window", "A desktop program from 1995, with push buttons and a trackbar for seeking.", ["screens"], W, H, [
        picture("Window", 0, 0, W, H, "window", fit="stretch", pixelated=True),
        text("Caption", 8, 3, 280, 18, "{player}", font=MONO, size=11, weight="700", color="#ffffffff", overflow="elide", transition="none"),
        key("Minimize", 288, "collapse", y=0),
        key("Close", 320, "hide", y=0),
        cover("Album cover", 11, 30, 96, 96, radius=0, placeholder="#ff000000", placeholderImage="asset:disc", click="playpause"),
        picture("Playing", 124, 47, 12, 12, "lamp-play", show="playing", pixelated=True),
        picture("Paused", 124, 47, 12, 12, "lamp-pause", show="paused", pixelated=True),
        text("Position", 148, 33, 132, 38, "{position}", font=DIGITS, size=30, color=GREEN, tabular=True, overflow="shrink"),
        text("Duration", 280, 53, 55, 16, "{duration}", font=MONO, size=11, color=DIM, align="right", tabular=True),
        text("Title", 124, 76, 211, 26, "{title}", font=MONO, size=22, color=GREEN, transition="none"),
        text("Artist", 124, 102, 211, 18, "{artist}", font=MONO, size=11, color=DIM, transition="none"),
        picture("Thumb", 10, 132, 11, 20, "thumb", pixelated=True, follow={"source": "position", "x": 320}),
        progress("Trackbar", 15.5, 130, 320, 28, track=CLEAR, color=CLEAR, color2=CLEAR, knob=False),
        key("Previous", 9, "previous"),
        key("Back ten seconds", 43, "seekback"),
        key("Play", 77, "playpause", "play", show="paused"),
        key("Pause", 77, "playpause", "pause", show="playing"),
        key("Forward ten seconds", 111, "seekfwd"),
        key("Next", 145, "next"),
        key("Mute", 185, "mute", imageOn="asset:muted"),
        text("Volume", 225, 171, 42, 16, "{volume}", font=MONO, size=11, color="#ff000000", align="center", tabular=True),
        key("Volume down", 277, "voldown"),
        key("Volume up", 311, "volup"),
    ], window=WHOLE, sample=5)
