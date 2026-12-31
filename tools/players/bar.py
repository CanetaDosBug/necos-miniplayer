"""A thin strip for the edge of the screen. The strip itself is the progress bar: what has been
played is a shade of the album's color, behind the title."""
from .kit import LEFT, RIGHT, button, cover, frame, free, player, progress, text

W, H = 336, 52
INK, QUIET = "auto:light", "auto:light/92"
WHOLE_BOX = {"h": "stretch", "v": "stretch"}
FLAT = dict(shape="rect", fillType="solid", strokeType="none")
TEXT = H + 14          # where the words start: past the cover
KEY = 36
R = 6
PLAYED = "auto:main/30"


def line(name, y, h, what, size, weight, color, room, **p):
    return text(name, TEXT, y, W - TEXT - room, h, what, font="Libre Franklin", size=size, weight=weight, color=color,
                pin={"h": "stretch", "v": "center"}, **p)


def key(name, right, action, icon, **p):
    return button(name, W - right - KEY, (H - KEY) / 2, KEY, KEY, action, style="plain", color=INK, iconScale=icon, pin=RIGHT, **p)


PLAYER = player(
    "bar", "Bar", "A thin strip that fills up with the album's color as the song plays.",
    ["minimal", "everyday", "wide"], W, H, [
        frame("Strip", 0, 0, W, H, radius=R, fill="auto:dark", pin=WHOLE_BOX, **FLAT),
        progress("Played", H, 0, W - H - R, H, thickness=H, ends="square", knob=False, interactive=False,
                 color=PLAYED, color2=PLAYED, track="#00000000", pin=WHOLE_BOX),
        # The played part is cut straight: its last few pixels, with the strip's round corners, come in as the song ends.
        frame("Played, round end", W - R, 0, R, H, corners=[0, R, R, 0], radius=0, fill=PLAYED, opacity=0,
              follow={"source": "position", "opacity": 1, "from": .975}, pin={"h": "right", "v": "stretch"}, **FLAT),
        cover("Cover", 0, 0, H, H, corners=[R, 0, 0, R], radius=0, placeholder="auto:light/20", placeholderImage="asset:no-cover",
              transition="slideup", pin=LEFT),
        frame("Edge", 0, 0, W, H, shape="rect", radius=R, fillType="none", strokeType="solid", stroke="#578c8c8c", strokeWidth=1, pin=WHOLE_BOX),

        line("Title", 8, 20, "{title}", 15, 600, INK, 86, overflow="elide", show="nothover"),
        line("Artist", 27, 17, "{artist}", 13, 400, QUIET, 86, overflow="elide", show="nothover"),
        line("Title, mouse over", 8, 20, "{title}", 15, 600, INK, 122, show="hover"),
        line("Times, mouse over", 27, 17, "{position} / {duration}", 13, 400, QUIET, 122, tabular=True, show="hover"),

        progress("Seek", H, H - 12, W - H - R, 12, thickness=3, ends="square", edge="bottom", knob=False,
                 color=INK, color2=INK, track="auto:light/22", show="hover", pin={"h": "stretch", "v": "bottom"}),
        key("Previous", 78, "previous", .46, show="hover"),
        key("Play / pause", 42, "playpause", .54),
        key("Next", 6, "next", .46),
    ], window=dict(free(264, H, 640, H), songChange="none", clickEffect="none"))
