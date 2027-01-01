"""The album cover as a painting: a carved frame on the wall (your wallpaper) and the label next to it."""
from .kit import *

W, H = 390, 250
FX, FY, FRAME, ROOM = 8, 6, 226, 14      # the frame; its picture has room around it for the shadow
LX, LY, LW, LH = 244, 70, 138, 162       # the label, down to where the frame ends
INK, GREY, TRACK = "#ff26221d", "#ff625b50", "#ffc9c1b2"
SERIF = "Libre Caslon Text"
IN, WIDE = LX + 12, LW - 24


def line(name, x, w, show, **p):
    return progress(name, x, LY + 107, w, 14, style="bar", thickness=1.5, color=INK, color2=INK, track=TRACK,
                    show=show, **p)


def key(name, x, size, action, scale):
    return button(name, x, LY + 140 - size / 2, size, size, action, style="plain", color=INK, iconScale=scale,
                  show="hover", hover="none", press="squish", ripple=False)


PLAYER = player(
    "museum", "Museum", "The album cover in a carved frame, with the song on the wall label.", ["paper"], W, H, [
        cover("Painting", FX + 40, FY + 40, FRAME - 80, FRAME - 80, radius=0, placeholderImage="asset:canvas", transition="fade"),
        picture("Frame", FX - ROOM, FY - ROOM, FRAME + 2 * ROOM, FRAME + 2 * ROOM, "frame"),
        picture("Label", LX - ROOM, LY - ROOM, LW + 2 * ROOM, LH + 2 * ROOM, "label"),
        text("Artist", IN, LY + 11, WIDE, 34, "{artist}", font=SERIF, size=13, minSize=12, weight=600, color=INK,
             overflow="fit", valign="top", transition="fade"),
        text("Title", IN, LY + 46, WIDE, 60, "{title}", font=SERIF, italic=True, size=18, minSize=12, color=INK,
             overflow="fit", valign="top", transition="fade"),
        line("Line", IN, WIDE, "nothover", knob=False),
        line("Line and handle", IN - 4, WIDE + 8, "hover", knob=True, knobSize=0.8, knobColor=INK),
        text("Album", IN, LY + 121, WIDE, 17, "{album}", font=SERIF, size=12, color=GREY, overflow="elide", show="nothover"),
        text("Length", IN, LY + 137, 50, 17, "{duration}", font=SERIF, size=12, color=GREY, tabular=False, show="nothover"),
        text("Paused", IN + 50, LY + 137, WIDE - 50, 17, "{status}", font=SERIF, italic=True, size=12, color=GREY, align="right",
             overflow="elide", show="pausedrest"),
        key("Previous", IN - 6, 32, "previous", 0.62),
        key("Play / pause", IN + WIDE / 2 - 19, 38, "playpause", 0.7),
        key("Next", IN + WIDE - 26, 32, "next", 0.62),
    ], window=dict(WHOLE, songChange="none", clickEffect="none"), sample=0)
