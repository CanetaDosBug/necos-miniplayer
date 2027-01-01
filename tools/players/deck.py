"""A cassette deck's front: the album cover is behind the glass of its door."""
from .kit import *

W, H = 388, 232
FRANKLIN = "Libre Franklin"
INK, SOFT = "#ff212327", "#ff45474b"       # printed on the aluminium
CREAM = "#ffe6e3c8"                        # the counter's figures and the needles
DIAL_L, DIAL_R, DIAL_Y, DW, DH = 19.75, 110, 168.75, 88.5, 40.5
AXIS, REACH = -33, 60.5                    # the needles hang from above the glass
KNOB_X, KNOB_Y = 343, 189.5
SLOT_X, SLOT_W, SLOT_Y = 227, 142, 127.5   # where the slider's middle can go


def key(name, action, sign, y):
    lamp = {"imageOn": "asset:play-on"} if action == "playpause" else {}
    return button(name, 15.5, y, 57, 39, action, style="plain", image="asset:" + sign, imageDown="asset:%s-down" % sign, **lamp,
                  iconScale=1, press="none", hover="none", ripple=False)


def needle(side, x, source):
    return picture("%s needle" % side, x + DW / 2 - 4, DIAL_Y + AXIS, 8, REACH, "needle", fit="stretch", rotation=34,
                   follow={"source": source, "turn": -68, "originX": 0.5, "originY": 0})


PLAYER = player(
    "deck", "Cassette deck", "The album cover sits behind the glass of the deck's door, and the slider follows the song.", ["hifi"], W, H, [
        cover("Album cover", 91, 23, 105, 105, radius=2, placeholder="#ff232427", placeholderImage="asset:empty", click="playpause"),
        picture("Left meter", DIAL_L, DIAL_Y, DW, DH, "dial", fit="stretch"),
        picture("Right meter", DIAL_R, DIAL_Y, DW, DH, "dial", fit="stretch"),
        needle("Left", DIAL_L, "vuLeft"), needle("Right", DIAL_R, "vuRight"),
        picture("Front", 0, 0, W, H, "front", fit="stretch"),
        key("Previous", "previous", "prev", 15.5), key("Play / pause", "playpause", "play", 56), key("Next", "next", "next", 96.5),
        text("Artist", 222, 12, 152, 18, "{artist}", font=FRANKLIN, size=13, weight="500", color=SOFT, overflow="fit", minSize=13, outline="raised", outlineColor="#73ffffff"),
        text("Title", 222, 31, 152, 54, "{title}", font=FRANKLIN, size=17, weight="600", color=INK, overflow="fit", minSize=14, valign="top", outline="raised", outlineColor="#73ffffff"),
        text("Length", 314, 92, 60, 18, "{duration}", font=FRANKLIN, size=12, weight="500", color=SOFT, align="right", tabular=True, outline="raised", outlineColor="#73ffffff"),
        progress("Seek", SLOT_X, SLOT_Y - 12, SLOT_W, 24, style="line", color="#00000000", color2="#00000000", track="#00000000", knob=False),
        picture("Slider", SLOT_X - 8, SLOT_Y - 11.5, 16, 23, "thumb", fit="stretch", follow={"source": "position", "x": SLOT_W}),
        text("Counter", 222, 177.5, 64, 23.5, "{position}", font=FRANKLIN, size=15, weight="600", color=CREAM, align="center", tabular=True),
        picture("Knob ring", KNOB_X - 25.5, KNOB_Y - 25.5, 51, 51, "gear", fit="stretch", follow={"source": "volume", "turn": 300}),
        picture("Knob cap", KNOB_X - 17.5, KNOB_Y - 17.5, 35, 35, "cap", fit="stretch"),
        volume("Volume", KNOB_X - 24, KNOB_Y - 24, 48, 48, style="knob", target="app", color="#00000000", bg="#00000000", fillColor="#00000000", track="#00000000"),
    ], window=WHOLE, sample=4)
