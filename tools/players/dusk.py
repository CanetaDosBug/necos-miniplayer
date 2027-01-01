"""The moon is the seek handle. The cloud bank passes in front of it."""
from .kit import *

W, H = 384, 224
LIGHT, ROSE, CLEAR = "#fffff7e2", "#ffffbdac", "#00000000"


def drift(name, src, top, height, speed):
    return picture(name, 0, top, W, height, src, fit="tile", tileHeight=height,
                   pixelated=True, scrollX=-speed, scrollWhen="music")


def key(name, x, src, action):
    return button(name, x, 178, 36, 36, action, style="plain", image="asset:" + src,
                  imageOn="asset:pause" if action == "playpause" else "", show="hover",
                  pixelated=True, hover="none", iconScale=1, ripple=False)


PLAYER = player(
    "dusk", "Dusk", "Drag the moon across the mountains to move through the song.", ["screens"], W, H, [
        drift("Sky", "sky", 0, H, 0.25),
        picture("Moon", 8, 14, 90, 90, "moon", fit="stretch", pixelated=True, follow={"source": "position", "x": W - 106}),
        drift("Clouds", "clouds", 0, 60, 1.5),
        drift("Summit", "summit", 84, 140, 0.5),
        drift("Ridge", "ridge", 104, 120, 1),
        drift("Forest", "forest", 114, 110, 2),
        drift("Firs", "firs", 106, 118, 3),
        progress("Moon path", 53, 14, W - 106, 90, color=CLEAR, color2=CLEAR, track=CLEAR, knob=False),
        text("Title", 18, 152, W - 36, 32, "{title}", font="Departure Mono", size=22, color=LIGHT, click="playpause"),
        picture("Paused", 302, 178, 36, 36, "pause", pixelated=True, show="pausedrest"),
        text("Artist", 18, 180, 272, 30, "{artist}", font="Departure Mono", size=22, color=ROSE, show="nothover"),
        text("Artist, mouse over", 18, 180, 230, 30, "{artist}", font="Departure Mono", size=22, color=ROSE, show="hover"),
        key("Previous", 266, "previous", "previous"),
        key("Play / pause", 302, "play", "playpause"),
        key("Next", 338, "next", "next"),
    ], window=WHOLE, sample=1)
