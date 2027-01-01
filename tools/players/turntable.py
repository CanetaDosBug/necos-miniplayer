"""A record player seen from above: the album cover is the label of the record, and the arm crosses it as the song plays."""
from .kit import *

W, H = 302, 264
FRANKLIN = "Libre Franklin"
INK, DIM = "#fff1efe9", "#ffbcc2ca"
CX, CY, LABEL = 113.25, 108.4, 37.5           # the record's middle, and the size of its label
AXIS_X, AXIS_Y = 239.3, 57.7                  # what the arm turns round
ARM_W, ARM_H, AXIS_IN_X, AXIS_IN_Y = 23.08, 213, 0.4844, 0.2709
FIRST_GROOVE, LABEL_EDGE = 31.8, 51.9         # degrees: the stylus over the first groove, and just before the label
RPM = 33.333


def arm(name, src, dx=0, dy=0, pad=0):
    w, h = ARM_W + 2 * pad, ARM_H + 2 * pad
    ox, oy = pad + ARM_W * AXIS_IN_X, pad + ARM_H * AXIS_IN_Y
    return picture(name, AXIS_X - ox + dx, AXIS_Y - oy + dy, w, h, src, fit="stretch", rotation=FIRST_GROOVE,
                   follow={"source": "position", "turn": LABEL_EDGE - FIRST_GROOVE, "originX": round(ox / w, 4), "originY": round(oy / h, 4)})


def switch(name, action, x, **p):
    return button(name, x - 17, 171, 34, 34, action, style="plain", image="asset:switch-off", iconScale=1, press="none", hover="none", ripple=False, **p)


PLAYER = player(
    "turntable", "Turntable", "The album cover is the record's label, and the arm crosses the record as the song plays.", ["hifi"], W, H, [
        picture("Turntable", 0, 0, W, H, "front", fit="stretch"),
        cover("Album cover", CX - LABEL, CY - LABEL, 2 * LABEL, 2 * LABEL, shape="circle", placeholder="#ffe7dec9", placeholderImage="asset:label", click="playpause",
              anim={"type": "spin", "speed": round(RPM / 60 * 2, 3), "when": "music"}),
        picture("Pin", CX - 3, CY - 3, 6, 6, "pin", fit="stretch"),
        frame("Lamp, off", 239, 151.5, 7, 7, shape="circle", fillType="solid", fill="#ff2a100b", strokeType="none", gloss=.22, bevel=.55, bevelSize=1, show="paused"),
        picture("Lamp", 239, 151.5, 7, 7, "lamp", fit="stretch", show="playing"),
        switch("Previous", "previous", 209.5, imageDown="asset:switch-on"),
        switch("Play / pause", "playpause", 242.5, imageOn="asset:switch-on"),
        switch("Next", "next", 275.5, imageDown="asset:switch-on"),
        arm("Arm's shadow", "arm-shadow", 2.5, 4, pad=4),
        arm("Arm", "arm"),
        text("Title", 14, 219, 274, 21, "{title}", font=FRANKLIN, size=16, weight="600", color=INK),
        text("Artist", 14, 239.5, 184, 17, "{artist}", font=FRANKLIN, size=12.5, weight="500", color=DIM, overflow="fit", minSize=12.5, show="nothover"),
        text("Times", 202, 239.5, 86, 17, "{position} / {duration}", font=FRANKLIN, size=12.5, weight="500", color=DIM, align="right", tabular=True, show="nothover"),
        text("Position, mouse over", 14, 239.5, 44, 17, "{position}", font=FRANKLIN, size=12.5, weight="500", color=DIM, tabular=True, show="hover"),
        text("Length, mouse over", 244, 239.5, 44, 17, "{duration}", font=FRANKLIN, size=12.5, weight="500", color=DIM, align="right", tabular=True, show="hover"),
        progress("Seek line", 54, 241, 194, 14, style="line", color=INK, color2=INK, track="#59f1efe9", thickness=2.5, knobColor=INK, knobSize=1.1, show="hover"),
    ], window=WHOLE, sample=6)
