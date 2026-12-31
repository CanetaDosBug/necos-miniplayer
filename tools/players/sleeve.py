"""The album as a record in a walnut stand: its cover is a worn 12-inch sleeve, with the record half out, turning."""
from .kit import *

W, H = 344, 258
FRANKLIN = "Libre Franklin"
INK, DIM = "#fff5eddf", "#ffd0bea6"
SX, SY, SLEEVE = 33, 5.5, 184                 # the sleeve stands in the slot of the stand
CX, CY, LABEL = 223, 101.88, 30               # the record's middle, and the size of its label
ROW = 229.5
TURN = {"type": "spin", "speed": 1.111, "when": "music"}      # 33 1/3 turns a minute


def key(name, action, x, icon=0.54):
    return button(name, x, ROW - 17, 34, 34, action, style="plain", color=INK, iconScale=icon, press="squish", hover="none", ripple=False, show="hover")


PLAYER = player(
    "sleeve", "Record sleeve", "The album stands in a wooden stand, with the record half out of its sleeve and turning while music plays.", ["hifi"], W, H, [
        picture("Stand and record", 0, 0, W, H, "stand", fit="stretch"),
        cover("Label", CX - LABEL, CY - LABEL, 2 * LABEL, 2 * LABEL, shape="circle", look="duotone", ink="#ff2b2522", paper="auto:main", contrast=1.3,
              placeholder="#ff000000", placeholderImage="asset:ink", anim=TURN),
        picture("Label's print", CX - LABEL, CY - LABEL, 2 * LABEL, 2 * LABEL, "label", fit="stretch", anim=TURN),
        picture("Sleeve's shadow", 217, 8, 44, 182, "shade", fit="stretch"),
        cover("Album cover", SX, SY, SLEEVE, SLEEVE, shape="rounded", radius=1, placeholder="#ffa58a6b", placeholderImage="asset:plain", click="playpause"),
        picture("Light", SX, SY, SLEEVE, SLEEVE, "light", fit="stretch"),
        picture("Wear", SX, SY, SLEEVE, SLEEVE, "wear", fit="stretch"),
        text("Title", 24, 198, 296, 22, "{title}", font=FRANKLIN, size=17, weight="600", color=INK),
        text("Artist", 24, 220.5, 196, 18, "{artist}", font=FRANKLIN, size=13, weight="500", color=DIM, overflow="fit", minSize=13),
        text("Times", 230, 220.5, 90, 18, "{position} / {duration}", font=FRANKLIN, size=13, weight="500", color=DIM, align="right", tabular=True, show="nothover"),
        key("Previous", "previous", 226.5), key("Play / pause", "playpause", 260.5, 0.6), key("Next", "next", 294.5),
        progress("Seek line", 24, 190, 296, 7, style="line", color=INK, color2=INK, track="#66f5eddf", thickness=4.5, knobColor=INK, knobSize=0.7, show="hover"),
    ], window=WHOLE, sample=7)
