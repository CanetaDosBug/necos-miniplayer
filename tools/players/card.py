"""The album cover, whole, and beside it the song on the cover's own dark color.
The first player people see: the title is always whole, and what you rarely need waits for the mouse."""
from .kit import LEFT, RIGHT, WIDE, button, cover, frame, free, player, progress, text, volume

W, H, R = 388, 144, 8
INK, QUIET = "auto:light", "auto:light/85"
FLAT = dict(shape="rect", fillType="solid", strokeType="none")
ALL = {"h": "stretch", "v": "stretch"}
X, RIGHT_EDGE = H + 18, W - 18       # the column of words
ROW, STEP = 111, 45                  # the middle of the buttons, and how far they are from one another


def words(name, y, h, what, size, weight, color=INK, **p):
    return text(name, X, y, RIGHT_EDGE - X, h, what, font="Libre Franklin", size=size, weight=weight, color=color, pin=WIDE, **p)


def key(name, middle, size, action, icon, **p):
    return button(name, middle - size / 2, ROW - size / 2, size, size, action, style="plain", color=INK, iconScale=icon, **p)


FIRST = X + 4.6                      # (so that the first sign starts where the words do)

PLAYER = player(
    "card", "Card", "The album cover, with the title and the buttons beside it on the cover's own dark color.",
    ["everyday"], W, H, [
        frame("Card", 0, 0, W, H, radius=R, fill="auto:dark", pin=ALL, **FLAT),
        cover("Cover", 0, 0, H, H, corners=[R, 0, 0, R], radius=0, placeholderImage="asset:sleeve", transition="fade", pin=LEFT),
        frame("Asleep while paused", 0, 0, W, H, radius=R, fill="auto:dark/40", show="paused", pin=ALL, **FLAT),
        frame("Edge", 0, 0, W, H, shape="rect", radius=R, fillType="none", strokeType="solid", stroke="#578c8c8c", strokeWidth=1, pin=ALL),

        words("Title", 9, 46, "{title}", 23, 600, overflow="fit", minSize=15, valign="bottom", lineHeight=.97, transition="fade"),
        words("Artist", 56, 18, "{artist}", 14, 400, QUIET, overflow="elide", transition="fade", show="nothover"),
        words("Times, mouse over", 56, 18, "{position} / {duration}", 14, 400, QUIET, tabular=True, show="hover"),
        progress("Progress", X, 76, RIGHT_EDGE - X, 14, thickness=3, ends="square", knob=False, color=INK, color2=INK, track="auto:light/24", pin=WIDE),
        progress("Seek handle", X - 5.5, 76, RIGHT_EDGE - X + 11, 14, thickness=3, ends="square", knobColor=INK, knobSize=1.1, color=INK, color2=INK,
                 track="#00000000", show="hover", pin=WIDE),

        key("Previous", FIRST, 36, "previous", .52, pin=LEFT),
        key("Play / pause", FIRST + STEP, 40, "playpause", .66, pin=LEFT),
        key("Next", FIRST + 2 * STEP, 36, "next", .52, pin=LEFT),
        key("Like", RIGHT_EDGE - 41, 30, "like", .58, activeColor=INK, show="hover", pin=RIGHT, hideBelowW=360),
        # (opened, its slider ends just before the "next" button, so the mouse never finds one in place of the other)
        volume("Volume", RIGHT_EDGE - 23, ROW - 15, 30, 30, style="pill", direction="left", length=62, color=INK, bg="auto:dark", fillColor=INK,
               track="auto:light/24", show="hover", pin=RIGHT, hideBelowW=386),
    ], window=dict(free(300, H, 640, H), songChange="none", clickEffect="none"), sample=0)
