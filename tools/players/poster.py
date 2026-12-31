"""A two-ink gig poster. The rule becomes the seek bar on hover."""
from .kit import WHOLE, frame, player, progress, text, transport

W, H = 380, 200
INK = "auto:dark"
PAPER = dict(shape="rect", radius=0, fillType="solid", strokeType="none")
SMALL = dict(font="Libre Franklin", color=INK, transition="none")

PLAYER = player(
    "poster", "Poster", "The title fills a gig poster in the album's colors.", ["everyday"], W, H, [
        frame("Paper", 0, 0, W, H, fill="auto:main", **PAPER),
        frame("Light ink", 0, 0, W, H, fill="auto:light/64", **PAPER),
        text("Title", 14, 0, 352, 150, "{title}", font="League Gothic", size=130, minSize=24, lineHeight=.85,
             color=INK, overflow="fit", valign="middle", transition="none"),
        frame("Rule", 16, 151, 348, 5, fill=INK, show="nothover", **PAPER),
        progress("Seek", 16, 146, 348, 15, thickness=5, edge="center", ends="square", knob=False,
                 color=INK, color2=INK, track="auto:dark/30", show="hover"),
        text("Artist", 16, 164, 235, 24, "{artist}", size=17, weight="700", overflow="fit", minSize=17, show="nothover", **SMALL),
        text("Artist, mouse over", 16, 164, 230, 24, "{artist}", size=17, weight="700", overflow="fit", minSize=17, show="hover", **SMALL),
        text("Times", 252, 165, 112, 22, "{position} / {duration}", size=14, weight="600", tabular=True, overflow="elide",
             align="right", show="nothover", **SMALL),
        transport(263, 161, INK, size=34, icon=.5, play_icon=.55, show="hover", ripple=False),
    ], window=dict(WHOLE, songChange="none", clickEffect="none"), sample=6)
