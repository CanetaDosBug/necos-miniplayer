"""Keep the three palettes of each moving strip in register even during a dissolve."""
from .kit import *

W, H = 384, 216
WHITE, CLEAR = "#ffffffff", "#00000000"
LIGHT = [
    ("Night", {}),
    ("Sunset", {"source": "position", "opacity": -1, "from": 0.58, "to": 0.84}),
    ("Day", {"source": "position", "opacity": -1, "from": 0.26, "to": 0.48}),
]


def key(name, x, src, action):
    return button(name, x, 34, 36, 36, action, style="plain", image="asset:" + src,
                  imageOn="asset:pause" if action == "playpause" else "", show="hover",
                  pixelated=True, hover="none", iconScale=1, ripple=False)


def strip(name, y, h, speed):
    return [picture(time + " " + name, 0, y, W, h, time.lower() + "-" + name,
                    fit="tile", pixelated=True, tileHeight=h, scrollX=speed, scrollWhen="music", follow=fade)
            for time, fade in LIGHT]


PLAYER = player(
    "ocean", "Ocean", "Drag along the horizon to move from daylight through sunset to night.", ["screens"], W, H, [
        strip("sky", 0, 164, -0.5),
        strip("clouds", 72, 92, -2),
        strip("water", 164, 52, 3),
        text("Title", 18, 10, W - 36, 32, "{title}", font="Departure Mono", size=22, color=WHITE, align="center", click="playpause"),
        text("Artist", 18, 37, W - 36, 30, "{artist}", font="Departure Mono", size=22, color="#ffcae7ff", align="center", show="nothover"),
        picture("Paused", 174, 66, 36, 36, "pause", pixelated=True, show="pausedrest"),
        key("Previous", 134, "previous", "previous"),
        key("Play / pause", 174, "play", "playpause"),
        key("Next", 214, "next", "next"),
        progress("Horizon line", 0, 158, W, 12, thickness=2, ends="square", knob=False, interactive=False, color=WHITE, color2=WHITE, track="#66ffffff", show="hover"),
        frame("Horizon mark", 0, 160, 4, 8, shape="rect", radius=0, fillType="solid", fill=WHITE, strokeType="none",
              show="hover", follow={"source": "position", "x": W - 4}),
        progress("Horizon", 0, 146, W, 36, color=CLEAR, color2=CLEAR, track=CLEAR, knob=False),
    ], window=WHOLE, sample=2)
