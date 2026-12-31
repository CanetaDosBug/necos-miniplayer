"""A pair of VU meters: the needles move with the sound of each channel, and the lamps behind them light up while music plays."""
from .kit import *

W, H = 388, 192
FRANKLIN = "Libre Franklin"
INK, DIM = "#ffefece5", "#ffb9b4ac"
LEFT, RIGHT, TOP_, DW, DH = 18, 200, 16, 170, 96       # the two dials
AXIS_X, AXIS_Y, REACH = DW / 2, 117, 92.5             # the needle's axis lies below the glass
REST, SWEEP = -50, 94                                  # degrees: at rest, and from there to +3 VU


def dial(side, x):
    return [picture("%s dial, lamp off" % side, x, TOP_, DW, DH, "dial-off", fit="stretch"),
            picture("%s dial, lamp on" % side, x, TOP_, DW, DH, "dial-on", fit="stretch", show="playing")]


def needle(side, x, source, name="needle", dx=0, dy=0):
    w = 10
    return picture("%s %s" % (side, "needle" if name == "needle" else "needle's shadow"), x + AXIS_X - w / 2 + dx, TOP_ + AXIS_Y - REACH + dy, w, REACH,
                   name, fit="stretch", rotation=REST, follow={"source": source, "turn": SWEEP, "originX": 0.5, "originY": 1})


def key(name, action, x):
    return button(name, x - 17, 146, 34, 34, action, style="plain", image="asset:key", imageDown="asset:key-down",
                  iconScale=0.52, press="none", hover="none", ripple=False)


PLAYER = player(
    "vu", "VU meters", "Two meters show how loud the left and right channels are, with the song printed below them.", ["hifi"], W, H, [
        dial("Left", LEFT), dial("Right", RIGHT),
        needle("Left", LEFT, "vuLeft", "needle-shadow", 1.3, 2.2), needle("Left", LEFT, "vuLeft"),
        needle("Right", RIGHT, "vuRight", "needle-shadow", 1.3, 2.2), needle("Right", RIGHT, "vuRight"),
        picture("Front", 0, 0, W, H, "front", fit="stretch"),
        progress("Seek line", LEFT, 119, RIGHT + DW - LEFT, 14, style="line", color="#ffd9d5cc", color2="#ffd9d5cc", track="#ff4b4643", thickness=6, knob=False),
        progress("Seek handle", LEFT - 4.5, 119, RIGHT + DW - LEFT + 9, 14, style="line", color="#ffd9d5cc", color2="#ffd9d5cc", track="#00000000", thickness=6,
                 knobColor="#fff3efe6", knobSize=0.68, show="hover"),
        text("Title", LEFT, 137, 230, 22, "{title}", font=FRANKLIN, size=17, weight="600", color=INK),
        text("Artist", LEFT, 159, 230, 18, "{artist}", font=FRANKLIN, size=13, weight="500", color=DIM, overflow="elide", show="nothover"),
        text("Times", LEFT, 159, 230, 18, "{position} / {duration}", font=FRANKLIN, size=13, weight="500", color=DIM, tabular=True, show="hover"),
        key("Previous", "previous", 274), key("Play / pause", "playpause", 315), key("Next", "next", 356),
    ], window=WHOLE, sample=2)
