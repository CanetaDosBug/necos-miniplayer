"""Steinlen's poster with the song on the bill. The lettering is his own, in two inks: one font has
only the big initials, the other only the small letters, so every line is set twice, in the same place."""
from .kit import *

W, H = 300, 264
BLACK, RED, CREAM, CLEAR = "#ff231e1c", "#ffa31a14", "#fffaeccf", "#00000000"
LEFT, WIDTH = 118, 168


def lettered(name, y, h, words, letters, initials, **p):
    p = dict(dict(overflow="fit", lineHeight=0.88, transition="fade"), **p)
    return [text(name, LEFT, y, WIDTH, h, words, font="asset:letters", color=letters, **p),
            text(name + " initials", LEFT, y, WIDTH, h, words, font="asset:initials", color=initials, **p)]


def key(name, x, size, src, action):
    return button(name, x, 226 - size / 2, size, size, action, style="plain", image="asset:" + src,
                  imageOn="asset:pause" if action == "playpause" else "", show="hover",
                  hover="none", press="squish", iconScale=1, ripple=False)


def line(name, x, w, show, **p):
    return progress(name, x, 184, w, 16, style="bar", thickness=2.6, color=BLACK, color2=BLACK, track=CLEAR,
                    show=show, **p)


PLAYER = player(
    "chat-noir", "Chat Noir", "The line under the cat gets longer as the song plays; when it stops, the cat closes its eyes.", ["paper"], W, H, [
        picture("Poster", 0, 0, W, H, "poster"),
        picture("Asleep", 76, 34, 36, 15, "asleep", show="paused"),         # (over its eyes)
        *lettered("Title", 66, 115, "{title}", RED, BLACK, size=60, minSize=19, valign="bottom"),
        line("Line", 104, 186, "nothover", knob=False),
        line("Line and handle", 99, 196, "hover", knob=True, knobColor=BLACK),   # (it leaves room for half a handle)
        text("With", LEFT, 193, WIDTH, 28, "{artist?avec}", font="asset:letters", size=24, color=CREAM, show="nothover"),
        *lettered("Artist", 217, 40, "{artist}", CREAM, CREAM, size=34, minSize=20, lineHeight=0.8, valign="top", show="nothover"),
        key("Previous", 114, 34, "previous", "previous"),
        key("Play / pause", 160, 44, "play", "playpause"),
        key("Next", 216, 34, "next", "next"),
    ], window=dict(WHOLE, songChange="none", clickEffect="none"), sample=0)
