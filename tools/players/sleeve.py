"""The album as a record in a walnut stand: its cover is a worn 12-inch sleeve. While music plays the record is half out,
turning; on pause it slides back in."""
from .kit import *

W, H = 344, 264
CASLON = "Libre Caslon Text"
GILT, DIM, BRASS = "#fff3dfb4", "#ffcfb48a", "#ffdcb469"  # letters in gold leaf; the inlaid line
SX, SY, SLEEVE = 33, 5.5, 184                 # the sleeve stands in the slot of the stand
CX, CY, LABEL = 223, 101.88, 30               # the record's middle, and the size of its label
ROW = 226
TURN = {"type": "spin", "speed": 1.111, "when": "music"}      # 33 1/3 turns a minute
IN = 72                                       # how far the record goes back into its sleeve
OUT = {"source": "playing", "x": IN}


def key(name, action, x, icon=0.58):
    return button(name, x, ROW - 16, 34, 32, action, style="plain", color=GILT, iconScale=icon, press="squish", hover="none", ripple=False, show="hover")


PLAYER = player(
    "sleeve", "Record sleeve", "The album on a walnut stand, with the record half out and turning while music plays; on pause it slides back in.", ["hifi"], W, H, [
        picture("Stand", 0, 0, W, H, "stand", fit="stretch"),
        picture("Record", 129 - IN, 0, 194, 196, "record", fit="stretch", follow=OUT),
        cover("Label", CX - LABEL - IN, CY - LABEL, 2 * LABEL, 2 * LABEL, shape="circle", look="duotone", ink="#ff2b2522", paper="auto:main", contrast=1.3,
              placeholder="#ff000000", placeholderImage="asset:ink", anim=TURN, follow=OUT),
        picture("Label's print", CX - LABEL - IN, CY - LABEL, 2 * LABEL, 2 * LABEL, "label", fit="stretch", anim=TURN, follow=OUT),
        picture("Sleeve's shadow", 217 - IN, 8, 44, 182, "shade", fit="stretch", follow=OUT),
        cover("Album cover", SX, SY, SLEEVE, SLEEVE, shape="rounded", radius=1, placeholder="#ffa58a6b", placeholderImage="asset:plain", click="playpause"),
        picture("Light", SX, SY, SLEEVE, SLEEVE, "light", fit="stretch"),
        picture("Wear", SX, SY, SLEEVE, SLEEVE, "wear", fit="stretch"),
        text("Title", 24, 198, 296, 24, "{title}", font=CASLON, size=18, weight="500", color=GILT),
        text("Artist", 24, 221, 196, 18, "{artist}", font=CASLON, italic=True, size=14, color=DIM, overflow="fit", minSize=14),
        text("Times", 230, 221, 90, 18, "{position} / {duration}", font=CASLON, size=13, color=DIM, align="right", tabular=True, show="nothover"),
        key("Previous", "previous", 226.5), key("Play / pause", "playpause", 260.5, 0.66), key("Next", "next", 294.5),
        progress("Inlaid line", 24, 242, 296, 9, style="line", color=BRASS, color2=BRASS, track="#00000000", thickness=2, knob=False),
        progress("Seek handle", 24, 242, 296, 9, style="line", color="#00000000", color2="#00000000", track="#00000000", thickness=2, knobColor=BRASS, knobSize=.94,
                 show="hover"),
    ], window=WHOLE, sample=7)
