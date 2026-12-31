"""A record player seen from above: the album cover is the label of the record, and the arm crosses it as the song plays."""
from .kit import *

W, H = 314, 264
FRANKLIN = "Libre Franklin"
INK, DIM = "#fff1efe9", "#ffbcc2ca"
CX, CY, LABEL = 117.75, 112.75, 39            # the record's middle, and the size of its label
AXIS_X, AXIS_Y = 248.88, 60                   # what the arm turns round
ARM_W, ARM_H, AXIS_IN_X, AXIS_IN_Y = 24, 221.5, 0.4844, 0.2709
FIRST_GROOVE, LABEL_EDGE = 31.8, 51.95        # degrees: the stylus over the first groove, and just before the label
RPM = 33.333


def arm(name, src, dx=0, dy=0, pad=0):
    w, h = ARM_W + 2 * pad, ARM_H + 2 * pad
    ox, oy = pad + ARM_W * AXIS_IN_X, pad + ARM_H * AXIS_IN_Y
    return picture(name, AXIS_X - ox + dx, AXIS_Y - oy + dy, w, h, src, fit="stretch", rotation=FIRST_GROOVE,
                   follow={"source": "position", "turn": LABEL_EDGE - FIRST_GROOVE, "originX": round(ox / w, 4), "originY": round(oy / h, 4)})


def switch(name, action, x, **p):
    return button(name, x - 17, 179, 34, 34, action, style="plain", image="asset:switch-off", iconScale=1, press="none", hover="none", ripple=False, **p)


PLAYER = player(
    "turntable", "Turntable", "The album cover is the record's label, and the arm crosses the record as the song plays.", ["hifi"], W, H, [
        picture("Turntable", 0, 0, W, H, "front", fit="stretch"),
        cover("Album cover", CX - LABEL, CY - LABEL, 2 * LABEL, 2 * LABEL, shape="circle", placeholder="#ffe7dec9", placeholderImage="asset:label", click="playpause",
              anim={"type": "spin", "speed": round(RPM / 60 * 2, 3), "when": "music"}),
        picture("Pin", CX - 3, CY - 3, 6, 6, "pin", fit="stretch"),
        frame("Lamp, off", 249, 159, 7, 7, shape="circle", fillType="solid", fill="#ff2a100b", strokeType="none", gloss=.22, bevel=.55, bevelSize=1, show="paused"),
        picture("Lamp", 249, 159, 7, 7, "lamp", fit="stretch", show="playing"),
        switch("Previous", "previous", 218.5, imageDown="asset:switch-on"),
        switch("Play / pause", "playpause", 252.5, imageOn="asset:switch-on"),
        switch("Next", "next", 286.5, imageDown="asset:switch-on"),
        arm("Arm's shadow", "arm-shadow", 2.5, 4, pad=4),
        arm("Arm", "arm"),
        text("Title", 14, 224, 286, 21, "{title}", font=FRANKLIN, size=16, weight="600", color=INK),
        text("Artist", 14, 242.5, 200, 17, "{artist}", font=FRANKLIN, size=12.5, weight="500", color=DIM, overflow="fit", minSize=12.5),
        text("Times", 214, 242.5, 86, 17, "{position} / {duration}", font=FRANKLIN, size=12.5, weight="500", color=DIM, align="right", tabular=True),
        progress("Seek line", 14, 217, 286, 7, style="line", color="#fff1efe9", color2="#fff1efe9", track="#59f1efe9", thickness=4.5, knobColor="#fff1efe9", knobSize=0.7, show="hover"),
    ], window=WHOLE, sample=6)
