"""A two-ink gig poster. The rule becomes the seek bar on hover."""
from .kit import WHOLE, frame, player, progress, text, transport

W, H = 380, 200
INK = "auto:dark"
PAPER = dict(shape="rect", radius=0, fillType="solid", strokeType="none")
SMALL = dict(font="Libre Franklin", color=INK, transition="none")
START, LONG, RULE = 16, 348, 153.5            # the rule: where it starts, its length and its middle


def stopped(name, x, w, h, fill):
    """While the song is paused, at its place on the rule."""
    return frame(name, START + x, RULE - h / 2, w, h, fill=fill, show="paused", follow=dict(source="position", x=LONG), **PAPER)


PLAYER = player(
    "poster", "Poster", "The title fills a gig poster in the album's colors.", ["everyday"], W, H, [
        frame("Paper", 0, 0, W, H, fill="auto:main", **PAPER),
        frame("Light ink", 0, 0, W, H, fill="auto:light/64", **PAPER),
        text("Title", 14, 0, 352, 150, "{title}", font="League Gothic", size=130, weight=700, minSize=24, lineHeight=.85,
             color=INK, overflow="fit", valign="middle", transition="none"),
        progress("Seek", START, RULE - 7.5, LONG, 15, thickness=5, edge="center", ends="square", knob=False,
                 color=INK, color2=INK, track="auto:dark/30"),
        stopped("Gap", -12, 24, 5, "auto:main"), stopped("Gap, light ink", -12, 24, 5, "auto:light/64"),
        stopped("Paused", -6, 4, 15, INK), stopped("Paused, second bar", 2, 4, 15, INK),
        text("Artist", 16, 164, 235, 24, "{artist}", size=17, weight="700", overflow="fit", minSize=17, show="nothover", **SMALL),
        text("Artist, mouse over", 16, 164, 230, 24, "{artist}", size=17, weight="700", overflow="fit", minSize=17, show="hover", **SMALL),
        text("Times", 252, 165, 112, 22, "{position} / {duration}", size=14, weight="600", tabular=True, overflow="elide",
             align="right", show="nothover", **SMALL),
        transport(274.5, 161, INK, size=34, icon=.5, play_icon=.55, show="hover", ripple=False),
    ], window=dict(WHOLE, songChange="none", clickEffect="none"), sample=6)
