"""Hiroshige's cat at the window, 1857. The geese in its sky cross it as the song plays: they are
where he drew them at the middle of the song."""
from .kit import *

W, H = 218, 360
X, WIDE = 22, 174                         # the printed area, and the caption under it
INK, FADED, TRACK = "#ff2b2825", "#ff675746", "#59675746"
SERIF = "Libre Caslon Text"
FLY, RISE = 74, 10                        # how far the geese go in a whole song
CAPTION = 302                             # where the title starts


def key(name, x, size, action, scale):
    return button(name, x - size / 2, 332 - size / 2, size, size, action, style="plain", color=INK, iconScale=scale,
                  show="hover", hover="none", press="squish", ripple=False)


PLAYER = player(
    "window-cat", "Cat at the window", "A woodblock print by Hiroshige; the geese cross its sky as the song plays.",
    ["paper"], W, H, [
        picture("Print", 0, 0, W, H, "print"),
        picture("Geese", 91 - FLY / 2, 59 + RISE / 2, 47, 37, "geese", follow={"source": "position", "x": FLY, "y": -RISE}),
        picture("Window bars", 46, 53, 129, 52, "bars"),
        picture("Seal, while paused", X + WIDE - 14, CAPTION - 16, 14, 14, "seal", show="pausedrest"),
        text("Artist", X, CAPTION - 17, WIDE - 20, 17, "{artist}", font=SERIF, italic=True, size=13, color=FADED,
             overflow="elide", show="nothover", transition="fade"),
        text("Title", X, CAPTION, WIDE, 34, "{title}", font=SERIF, size=16, minSize=13, lineHeight=0.9, color=INK,
             overflow="fit", valign="top", show="nothover", transition="fade"),
        # The buttons and time take the second row on hover.
        text("Title on one line", X, CAPTION, WIDE, 20, "{title}", font=SERIF, size=16, lineHeight=0.9, color=INK, overflow="fit", minSize=16,
             valign="top", show="hover", transition="none"),
        progress("Line", X - 4, CAPTION - 16, WIDE + 8, 14, style="bar", thickness=1.5, color=INK, color2=INK, track=TRACK,
                 knob=True, knobSize=0.8, knobColor=INK, show="hover"),
        key("Previous", X + 4, 32, "previous", 0.54),
        key("Play / pause", X + 41, 38, "playpause", 0.6),
        key("Next", X + 78, 32, "next", 0.54),
        text("Time", X + WIDE - 78, 323, 78, 17, "{position} / {duration}", font=SERIF, size=12, minSize=9, color=FADED, align="right",
             overflow="fit", tabular=False, show="hover"),
    ], window=dict(WHOLE, songChange="none", clickEffect="none"), sample=3)
