#!/usr/bin/env python3
"""Pixel fonts that are sharp at their own sizes.

Every dot of a pixel font has to cover whole pixels of the screen. Two things get in the way:

- The width of a letter is worked out in 64ths of a pixel and rounded down. With 550 units to the em
  (Departure Mono), 14 pixels come out as 13 63/64, and eight letters later the words stand between
  two pixels. With 64 units to a dot there is nothing left to round.
- PostScript outlines (.otf) are drawn a little bolder at small sizes. TrueType ones are drawn as
  they are.

    python3 tools/dot_font.py DepartureMono-Regular.otf 11
    python3 tools/dot_font.py Bedstead.otf 20

The number says how many dots high an em is. The font goes to fonts/, as a .ttf.
"""
import sys
from pathlib import Path

from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont, newTable
from fontTools.ttLib.scaleUpem import scale_upem

FONTS = Path(__file__).resolve().parent.parent / "fonts"
DOT = 64  # units


def truetype(font, draw=None):
    """Turns PostScript outlines into TrueType ones. They are all straight lines: no point moves.
    `draw(name, pen)` draws a letter (as it is, when there is none)."""
    order, letters, shapes = font.getGlyphOrder(), font.getGlyphSet(), {}
    for name in order:
        pen = TTGlyphPen(None)
        (draw or (lambda n, p: letters[n].draw(p)))(name, Cu2QuPen(pen, max_err=.5, reverse_direction=True))
        shapes[name] = pen.glyph()
    font["loca"], glyf = newTable("loca"), newTable("glyf")
    glyf.glyphOrder, glyf.glyphs = order, shapes
    font["glyf"] = glyf
    for name in order:
        shapes[name].recalcBounds(glyf)
        font["hmtx"][name] = (font["hmtx"][name][0], shapes[name].xMin if shapes[name].numberOfContours else 0)
    counts = font["maxp"]
    counts.tableVersion, counts.maxZones = 0x00010000, 1
    for what in ("TwilightPoints", "Storage", "FunctionDefs", "InstructionDefs", "StackElements", "SizeOfInstructions", "ComponentElements",
                 "Points", "Contours", "CompositePoints", "CompositeContours", "ComponentDepth"):
        setattr(counts, "max" + what, 0)
    for table in ("CFF ", "VORG"):
        if table in font:
            del font[table]
    post = font["post"]
    post.formatType, post.extraNames, post.mapping = 3.0, [], {}  # (the letters' names are for editors)
    font.sfntVersion = "\0\1\0\0"


def main(source, dots):
    font = TTFont(source)
    truetype(font)
    scale_upem(font, DOT * int(dots))
    target = FONTS / (Path(source).stem + ".ttf")
    font.save(target)
    print(f"{target.name}: {len(font.getGlyphOrder())} letters, {target.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main(*sys.argv[1:])
