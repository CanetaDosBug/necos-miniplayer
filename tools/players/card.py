"""The cover fills the left of the card and melts into its own dark color, where the words are.
The first player people see: the title is always whole, and what you rarely need waits for the mouse."""
from .kit import LEFT, RIGHT, WIDE, button, cover, frame, free, player, progress, text, volume

W, H, R = 388, 144, 10
INK, QUIET = "auto:light", "auto:light/85"
FLAT = dict(shape="rect", fillType="solid", strokeType="none")
ALL = {"h": "stretch", "v": "stretch"}
ART, CLEAR = 188, 68                 # how wide the cover is, and how much of it is left alone
X, RIGHT_EDGE = 172, W - 18          # the column of words
ROW = 110                            # the middle of the buttons


def melt(name, x, middle):
    """Two of these, one over the other, make a curve without a visible start or end."""
    return frame(name, x, 0, ART - x + 1, H, shape="rect", radius=0, fillType="linear", angle=90, strokeType="none",
                 fill="auto:dark/0", fill2="auto:dark/%d" % middle, fill3="auto:dark", pin=LEFT)


def words(name, y, h, what, size, weight, color=INK, **p):
    return text(name, X, y, RIGHT_EDGE - X, h, what, font="Libre Franklin", size=size, weight=weight, color=color, pin=WIDE, **p)


def key(name, x, size, action, **p):
    return button(name, x, ROW - size / 2, size, size, action, **p)


PLAYER = player(
    "card", "Card", "The album cover melts into its own dark color, with the title and the buttons beside it.",
    ["everyday"], W, H, [
        frame("Card", 0, 0, W, H, radius=R, fill="auto:dark", pin=ALL, **FLAT),
        cover("Cover", 0, 0, ART, H, corners=[R, 0, 0, R], radius=0, placeholderImage="asset:no-cover", transition="fade", pin=LEFT),
        melt("Melt", CLEAR, 25), melt("Melt, second half", CLEAR + (ART - CLEAR) * .2, 40),
        frame("Asleep while paused", 0, 0, W, H, radius=R, fill="auto:dark/45", show="paused", pin=ALL, **FLAT),
        frame("Edge", 0, 0, W, H, shape="rect", radius=R, fillType="none", strokeType="solid", stroke="#578c8c8c", strokeWidth=1, pin=ALL),

        words("Title", 10, 44, "{title}", 22, 600, overflow="fit", minSize=15, valign="bottom", lineHeight=.97, transition="fade"),
        words("Artist", 55, 17, "{artist}", 13, 400, QUIET, overflow="elide", transition="fade", show="nothover"),
        words("Times, mouse over", 55, 17, "{position} / {duration}", 13, 400, QUIET, tabular=True, show="hover"),
        progress("Progress", X, 74, RIGHT_EDGE - X, 14, thickness=3, ends="square", knob=False, color=INK, color2=INK, track="auto:light/24", pin=WIDE),
        progress("Seek handle", X - 5.5, 74, RIGHT_EDGE - X + 11, 14, thickness=3, ends="square", knobColor=INK, knobSize=1.1, color=INK, color2=INK,
                 track="#00000000", show="hover", pin=WIDE),

        key("Previous", X - 13, 34, "previous", style="plain", color=INK, iconScale=.5, pin=LEFT),
        key("Play / pause", X + 32, 38, "playpause", style="circle", color="auto:dark", bg=INK, iconScale=.5, pin=LEFT),
        key("Next", X + 78, 34, "next", style="plain", color=INK, iconScale=.5, pin=LEFT),
        key("Like", RIGHT_EDGE - 56, 30, "like", style="plain", color=INK, activeColor=INK, iconScale=.55, show="hover", pin=RIGHT, hideBelowW=360),
        # (opened, its slider ends just before the "next" button, so the mouse never finds one in place of the other)
        volume("Volume", RIGHT_EDGE - 22, ROW - 15, 30, 30, style="pill", direction="left", length=62, color=INK, bg="auto:dark", fillColor=INK,
               track="auto:light/24", show="hover", pin=RIGHT, hideBelowW=386),
    ], window=dict(free(320, H, 640, H), songChange="none", clickEffect="none"), sample=1)
