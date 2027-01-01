"""The spine of the album on a shelf, printed in the main color of its cover and worn where hands and
shelves touch it: artist, title, and the length where a volume has its number."""
from .kit import WHOLE, button, frame, picture, player, progress, text

W, H = 44, 348
INK, FAINT = "auto:text", "auto:text/45"
MID, LINE = 19, 38                             # the middle of the print; the line that grows while the song plays
HEAD, FOOT = 108, 304                          # the two rules across: artist | title | length
START, LONG = 11, H - 22                       # the line's own ends, clear of the worn ones


def along(make, name, y, length, thick, *what, x=MID, **p):
    """A layer turned by a quarter: it reads from top to bottom, as on a shelf."""
    return make(name, x - length / 2, y + length / 2 - thick / 2, length, thick, *what, rotation=90, **p)


def block(name, x, y, w, h, fill=INK, **p):
    return frame(name, x, y, w, h, **dict(dict(shape="rect", radius=0, fillType="solid", fill=fill, strokeType="none"), **p))


def mark(name, x, y, w, h, show, **p):
    """Something on the line, where the song is."""
    return block(name, LINE + x, START + y, w, h, **dict(p, show=show, follow=dict(source="position", y=LONG)))


def key(name, y, action, icon=.5):
    return button(name, MID - 17, y, 34, 34, action, style="plain", color=INK, iconScale=icon, ripple=False, show="hover")


def words(name, y, length, thick, what, size, **p):
    return along(text, name, y, length, thick, what, font="League Gothic", size=size, weight=700, color=INK, valign="middle",
                 overflow="fit", lineHeight=.86, transition="fade", **p)


def number(name, x, w, what, **p):
    return text(name, x, 313, w, 24, what, font="League Gothic", size=18, weight=700, color=INK, valign="middle", overflow="shrink", transition="none", **p)


PLAYER = player(
    "spine", "Spine", "The spine of the album on a shelf, in the color of its cover, worn at the edges.",
    ["everyday"], W, H, [
        frame("Printed board", 0, 0, W, H, shape="mask", maskImage="asset:shape", fillType="solid", fill="auto:main", strokeType="none"),
        picture("Grain and light", 0, 0, W, H, "board", fit="stretch"),
        block("Rule under the artist", 0, HEAD - .5, LINE, 1, FAINT), block("Rule over the length", 0, FOOT - .5, LINE, 1, FAINT),
        block("Line", LINE - .5, 0, 1, H, FAINT),
        along(progress, "Line so far", START, LONG, 3, x=LINE, thickness=3, ends="square", knob=False, interactive=False, color=INK, color2=INK, track="#00000000"),
        along(progress, "Seek, invisible", START, LONG, 8, x=W - 4, thickness=3, ends="square", knob=False, color="#00000000", color2="#00000000", track="#00000000"),
        mark("Paused", -4.5, 2, 9, 3, "pausedrest"), mark("Paused, second bar", -4.5, 7, 9, 3, "pausedrest"),
        mark("Handle", -3.5, -3.5, 7, 7, "hover", shape="rounded", radius=3.5),
        words("Artist", 14, 88, 36, "{artist}", 18, minSize=13, show="nothover"),
        words("Title", 119, 176, 36, "{title}", 28, minSize=15),
        number("Length", MID - 17, 34, "{duration}", align="center", show="nothover"),
        number("Time so far", MID - 11, 28, "{position}", show="hover"),
        key("Previous", 4, "previous", .47), key("Play / pause", 38, "playpause", .58), key("Next", 72, "next", .47),
        picture("Wear", 0, 0, W, H, "wear", fit="stretch"),
    ], window=dict(WHOLE, songChange="none", clickEffect="none"), sample=4)
