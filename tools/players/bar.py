"""A thin strip for the edge of the screen, with the time as a line along its foot."""
from .kit import LEFT, RIGHT, button, cover, frame, free, player, progress, text

W, H = 336, 52
INK, QUIET = "auto:light", "auto:light/96"
WHOLE_BOX = {"h": "stretch", "v": "stretch"}
FLAT = dict(shape="rect", fillType="solid", strokeType="none")
TEXT = H + 14          # where the words start: past the cover
KEY = 34


def line(name, y, h, what, size, weight, color, room, **p):
    return text(name, TEXT, y, W - TEXT - room, h, what, font="Libre Franklin", size=size, weight=weight, color=color,
                pin={"h": "stretch", "v": "center"}, **p)


def key(name, right, action, icon, **p):
    return button(name, W - right - KEY, (H - KEY) / 2 - 1, KEY, KEY, action, style="plain", color=INK, iconScale=icon, pin=RIGHT, **p)


def time_line(name, thickness, **p):
    return progress(name, H, H - 9, W - H, 9, thickness=thickness, ends="square", edge="bottom", knob=False, color=INK, color2=INK, track="auto:light/22",
                    pin={"h": "stretch", "v": "bottom"}, **p)


PLAYER = player(
    "bar", "Bar", "A thin strip for the edge of the screen; the line along its foot is the time.",
    ["everyday"], W, H, [
        frame("Strip", 0, 0, W, H, radius=0, fill="auto:dark", pin=WHOLE_BOX, **FLAT),
        cover("Cover", 0, 0, H, H, radius=0, placeholderImage="asset:record", transition="slideup", pin=LEFT),
        frame("Edge", 0, 0, W, H, shape="rect", radius=0, fillType="none", strokeType="solid", stroke="#578c8c8c", strokeWidth=1, pin=WHOLE_BOX),

        line("Title", 7, 20, "{title}", 15, 600, INK, 84, overflow="elide", show="nothover"),
        line("Artist", 26, 17, "{artist}", 13, 400, QUIET, 84, overflow="elide", show="nothover"),
        line("Title, mouse over", 7, 20, "{title}", 15, 600, INK, 118, show="hover"),
        line("Times, mouse over", 26, 17, "{position} / {duration}", 13, 400, QUIET, 118, tabular=True, show="hover"),

        time_line("Time", 3), time_line("Time, mouse over", 6, show="hover"),
        key("Previous", 7 + 2 * KEY, "previous", .60, show="hover"),
        key("Play / pause", 7 + KEY, "playpause", .64),
        key("Next", 7, "next", .60),
    ], window=dict(free(264, H, 640, H), songChange="none", clickEffect="none"), sample=5)
