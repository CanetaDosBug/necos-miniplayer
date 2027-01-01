"""Everything at hand on one grid of 44-pixel squares. Whatever has an amount is a square that
fills up: the time along the middle, the volume at the end of the last row."""
from .kit import LEFT, WIDE, button, cover, frame, free, player, progress, text

U, SEEK = 44, 30                     # one square of the grid; the height of the row for the time
W, H = 8 * U, 3 * U + SEEK
PAPER, INK, GREY, RULE, ON = "#fff1efea", "#ff1d1c1a", "#a61d1c1a", "#2e1d1c1a", "#ffd2301c"
FLAT = dict(shape="rect", radius=0, fillType="solid", strokeType="none")
ROW = 2 * U + SEEK                   # where the row of buttons starts
LOUD = 6 * U + 38                    # the volume starts beside its speaker
TOP_STRETCH, TOP_LEFT = {"h": "stretch", "v": "top"}, {"h": "left", "v": "top"}


def rule(name, x, y, w, h, pin):
    return frame(name, x, y, w, h, fill=RULE, pin=pin, **FLAT)


def words(name, x, y, w, h, what, size, weight, color=INK, pin=TOP_STRETCH, **p):
    return text(name, x, y, w, h, what, font="Libre Franklin", size=size, weight=weight, color=color, pin=pin, **p)


def key(name, column, action, icon=.46, **p):
    p = dict(dict(style="plain", color=INK, activeColor=ON), **p)
    return button(name, column * U, ROW, U, U, action, iconScale=icon, pin=TOP_LEFT, ripple=False, **p)


def amount(name, x, y, w, h, source):
    """Two layers: the album's color, and a little ink so that it also shows with a white cover."""
    p = dict(source=source, thickness=h, ends="square", knob=False, track="#00000000", pin=TOP_STRETCH)
    return [progress(name + ", color", x, y, w, h, color="auto:main/50", color2="auto:main/50", interactive=False, **p),
            progress(name, x, y, w, h, color="#1f1d1c1a", color2="#1f1d1c1a", **p)]


def mark(name, x, y, w, h, source):
    """The line an amount ends with. The layer is as wide as the amount, and only its left end is drawn: that way it stretches with it."""
    return frame(name, x, y, w, h, shape="custom", viewBox="0 0 %d %d" % (w, h), keepAspect=False, path="M0 0h1.5v%dH0z" % h,
                 fill=INK, fillType="solid", strokeType="none", follow={"source": source, "x": w}, pin=TOP_STRETCH)


PLAYER = player(
    "controls", "Controls", "Every control on one grid: time and volume are squares that fill up.",
    ["everyday"], W, H, [
        frame("Paper", 0, 0, W, H, fill=PAPER, pin=TOP_STRETCH, **FLAT),
        cover("Cover", 0, 0, 2 * U, 2 * U, radius=0, placeholderImage="asset:record", transition="slideleft", pin=TOP_LEFT),
        amount("Time", 0, 2 * U, W, SEEK, "position"), mark("Time mark", 0, 2 * U, W, SEEK, "position"),
        amount("Volume", LOUD, ROW, W - LOUD, U, "appVolume"), mark("Volume mark", LOUD, ROW, W - LOUD, U, "volume"),

        rule("Line beside the cover", 2 * U, 0, 1, 2 * U, TOP_LEFT),
        rule("Line above the time", 0, 2 * U, W, 1, TOP_STRETCH), rule("Line below the time", 0, ROW, W, 1, TOP_STRETCH),
        rule("Line beside the like button", 6 * U, ROW, 1, U, TOP_LEFT), rule("Line beside the speaker", LOUD, ROW, 1, U, TOP_LEFT),

        words("Title", 2 * U + 14, 9, W - 2 * U - 28, 50, "{title}", 20, 600, overflow="fit", minSize=15, valign="bottom", lineHeight=.98),
        words("Artist", 2 * U + 14, 2 * U - 27, W - 2 * U - 28, 18, "{artist}", 13, 500, GREY, overflow="fit", minSize=13),
        words("Time so far", 14, 2 * U + 6, 60, 18, "{position}", 12, 500, pin=TOP_LEFT, tabular=True),
        words("Length", W - 74, 2 * U + 6, 60, 18, "{duration}", 12, 500, pin={"h": "right", "v": "top"}, align="right", tabular=True),

        key("Shuffle", 0, "shuffle", .42, color=GREY), key("Previous", 1, "previous"),
        key("Play / pause", 2, "playpause", .5, style="rounded", radius=0, bg=INK, color=PAPER, hover="glow", press="none"),
        key("Next", 3, "next"), key("Repeat", 4, "repeat", .42, color=GREY), key("Like", 5, "like", .42),
        frame("Speaker", 6 * U + 12, ROW + 13, 18, 18, shape="custom", viewBox="0 0 24 24", fill=INK, fillType="solid", strokeType="none", pin=TOP_LEFT,
              path="M3 9v6h4l5 5V4L7 9H3zm13.5 3c0-1.77-1.02-3.29-2.5-4.03v8.05c1.48-.73 2.5-2.25 2.5-4.02zM14 3.23v2.06c2.89.86 5 3.54 5 6.71s-2.11 5.85-5 6.71v2.06c4.01-.91 7-4.49 7-8.77s-2.99-7.86-7-8.77z"),
        frame("Edge", 0, 0, W, H, shape="rect", radius=0, fillType="none", strokeType="solid", stroke="#401d1c1a", strokeWidth=1, pin=TOP_STRETCH),
    ], window=dict(free(7 * U, H, 640, H), songChange="none", clickEffect="none"), sample=7)
