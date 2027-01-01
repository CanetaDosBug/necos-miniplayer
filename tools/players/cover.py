"""Only the album cover, edge to edge. Everything else waits until the mouse is over it."""
from .kit import WHOLE, button, cover, frame, player, progress, text

S, M = 240, 16         # the square and its margin
INK = "auto:light"
FLAT = dict(shape="rect", radius=0, fillType="solid", strokeType="none")
MID = S / 2            # the middle of the buttons


def words(name, x, y, w, h, what, size, weight, show="hover", **p):
    return text(name, x, y, w, h, what, font="Libre Franklin", size=size, weight=weight, color=INK, show=show, transition="fade", **p)


def heading(after, show):
    return [words("Artist" + after, M, 13, S - 2 * M, 18, "{artist}", 13, 500, show, overflow="fit", minSize=13),
            words("Title" + after, M, 33, S - 2 * M, 57, "{title}", 22, 600, show, overflow="fit", minSize=15, valign="top", lineHeight=.98)]


def key(name, x, size, action, icon, **p):
    return button(name, x - size / 2, MID - size / 2, size, size, action, color=INK, iconScale=icon, **p)


PLAYER = player(
    "cover", "Cover", "The album cover and a thin line for the time; the title and the buttons come up under the mouse.",
    ["everyday"], S, S, [
        cover("Cover", 0, 0, S, S, radius=0, placeholderImage="asset:sleeve", transition="slideleft"),
        heading(", without a cover", "noart"),
        key("Play, while paused", S / 2, 52, "playpause", .52, style="circle", bg="auto:dark", show="paused"),
        frame("Shade", 0, 0, S, S, fill="auto:dark/78", show="hover", **FLAT),
        # Dark on both sides, so that the line shows on any cover and any wallpaper.
        frame("Base of the line", 0, S - 7, S, 7, fill="auto:dark", **FLAT),
        frame("Edge", 0, 0, S, S, shape="rect", radius=0, fillType="none", strokeType="solid", stroke="#578c8c8c", strokeWidth=1),
        progress("Progress", 0, S - 16, S, 14, thickness=3, ends="square", edge="bottom", knob=False, color=INK, color2=INK, track="#00000000"),

        heading("", "hover"),
        key("Previous", S / 2 - 62, 44, "previous", .5, style="plain", show="hover"),
        key("Play / pause", S / 2, 52, "playpause", .52, style="plain", show="hover"),
        key("Next", S / 2 + 62, 44, "next", .5, style="plain", show="hover"),
        words("Time", M, 208, 60, 16, "{position}", 12, 500, tabular=True),
        words("Length", S - M - 60, 208, 60, 16, "{duration}", 12, 500, align="right", tabular=True),
    ], window=dict(WHOLE, songChange="none", clickEffect="none"), sample=3)
