"""An FM tuner's front: the dial turns as the song plays, with the album cover in the middle of it."""
from .kit import *

W, H = 388, 230
CX, CY, R = 284, 125, 92           # the dial
FRANKLIN = "Libre Franklin"        # what its maker printed the front with
INK, DIM = "#ffefece5", "#ffb9b4ac"
KEYS = [("Previous", "previous", 37), ("Play / pause", "playpause", 78), ("Next", "next", 119), ("Like", "like", 160)]
SWEEP = 128.6                      # 88 and 108 MHz are this many degrees away from the top


def key(name, action, x):
    return button(name, x - 17, 95, 34, 34, action, style="plain", image="asset:key", imageDown="asset:key-down",
                  iconScale=0.52, press="none", hover="none", ripple=False)


def lamp(name, x, color, **p):
    return frame(name, CX + x - 3.5, 9.5, 7, 7, shape="circle", fillType="solid", fill=color, strokeType="none", gloss=.25, bevel=.45, bevelSize=1, **p)


PLAYER = player(
    "tuner", "FM tuner", "The dial turns as the song plays, and the album cover sits in the middle of it.", ["hifi"], W, H, [
        picture("Front", 0, 0, W, H, "front", fit="stretch"),
        picture("Dial", CX - R, CY - R, 2 * R, 2 * R, "scale", fit="stretch", rotation=SWEEP, follow={"source": "position", "turn": -2 * SWEEP}),
        frame("Needle", CX - 0.75, 22, 1.5, 23, shape="rect", radius=0, fillType="solid", fill="#ffe5522f"),
        cover("Album cover", CX - 47, CY - 47, 94, 94, shape="circle", placeholder="#ff3a3734", placeholderImage="asset:hub", click="playpause"),
        picture("Ring", CX - 50.25, CY - 50.25, 100.5, 100.5, "ring", fit="stretch"),
        lamp("Tuned lamp, off", 0, "#ff102012", show="paused"),
        lamp("Signal lamp, off", 46, "#ff2a100b", show="paused"),
        lamp("Tuned lamp", 0, "#ff7ee06a", show="playing"),
        lamp("Signal lamp", 46, "#ffe5522f", show="playing", react={"source": "level", "opacity": 1}),
        text("Title", 22, 18, 154, 24, "{title}", font=FRANKLIN, size=17, weight="600", color=INK),
        text("Artist", 22, 41, 154, 18, "{artist}", font=FRANKLIN, size=13, weight="500", color=DIM, overflow="fit", minSize=13),
        *[key(*k) for k in KEYS],
        volume("Volume", 39, 159, 50, 50, style="knob", target="app", color="#00000000", bg="#00000000", fillColor="#00000000", track="#00000000"),
        picture("Volume mark", 39, 159, 50, 50, "pointer", fit="stretch", rotation=-150, follow={"source": "volume", "turn": 300}),
        text("Position", 112, 164, 64, 26, "{position}", font=FRANKLIN, size=22, weight="500", color=INK, align="right", tabular=True),
        text("Length", 112, 188, 64, 18, "{duration}", font=FRANKLIN, size=13, weight="500", color=DIM, align="right", tabular=True),
    ], window=WHOLE, sample=6)
