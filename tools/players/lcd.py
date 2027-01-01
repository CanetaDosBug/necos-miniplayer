"""Pocket organiser with an ink layer just above the reflector."""
from .kit import WHOLE, button, cover, picture, player, progress, text

W, H = 316, 146
INK, MONO = "#ff293125", "Departure Mono"
SHADOW = dict(shadowX=1, shadowY=1.5, blur=2, glowColor="#98232b1e")
TYPE = dict(color=INK, transition="none", fx=SHADOW)


def key(name, x, w, action):
    src = "asset:" + action
    return button(name, x, 108, w, 34, action, style="plain", iconScale=1, image=src, imageDown=src + "-down",
                  press="none", hover="none", ripple=False)


PLAYER = player(
    "lcd", "LCD", "The cover and the time on the gray-green glass of a pocket organizer from the nineties.", ["screens"], W, H, [
        picture("Case and glass", 0, 0, W, H, "case", fit="stretch"),
        cover("Cover", 19, 19, 76, 76, radius=0, placeholder="#ffffffff", look="dither", cell=1, ink=INK, paper="#00000000", contrast=1.25,
              transition="none", fx=SHADOW, borderWidth=1, borderColor=INK, show="art"),  # (a white cover still has its edges)
        picture("Without a cover", 19, 19, 76, 76, "cassette", pixelated=True, show="noart", fx=SHADOW),
        text("Title", 105, 14, 192, 28, "{title}", font=MONO, size=22, **TYPE),
        text("Artist", 106, 40, 191, 16, "{artist}", font=MONO, size=11, overflow="elide", **TYPE),
        picture("Playing", 107, 65, 12, 12, "playing", show="playing", pixelated=True, fx=SHADOW),
        picture("Paused", 107, 65, 12, 12, "paused", show="paused", pixelated=True, fx=SHADOW),
        text("Position", 126, 54, 112, 34, "{position}", font="DSEG7 Classic", size=27, overflow="shrink", tabular=True, **TYPE),
        text("Length", 238, 71, 59, 16, "{duration}", font=MONO, size=11, align="right", tabular=True, **TYPE),
        progress("Seek", 106, 83, 191, 18, style="segments", thickness=6, ends="square", knob=False,
                 color=INK, color2=INK, track="#39293125", fx=SHADOW),
        key("Volume down", 8, 44, "voldown"),
        key("Volume up", 52, 44, "volup"),
        key("Previous", 130, 52, "previous"),
        key("Play / pause", 182, 74, "playpause"),
        key("Next", 256, 52, "next"),
    ], window=dict(WHOLE, songChange="none", clickEffect="none"), sample=4)
