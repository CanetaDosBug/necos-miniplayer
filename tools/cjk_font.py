#!/usr/bin/env python3
"""fonts/NecoPixel.otf: the Japanese, Korean and Chinese letters of the pixel players.

Their own fonts only have Latin letters, and the system's smooth ones look out of place next to
them. These come from Fusion Pixel (12 dots to a letter, SIL OFL 1.1), which has far more than is
needed: this keeps the letters the national standards list, makes a dot as large as one of
Departure Mono's (an eleventh of the font's size) and sets them a dot lower, so that they stand in
the middle of a line made for its capitals.

    python3 tools/cjk_font.py fusion-pixel-12px-proportional-ja.otf
"""
import sys
from pathlib import Path

from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.pens.transformPen import TransformPen
from fontTools.subset import Options, Subsetter
from fontTools.ttLib import TTFont

NAME = "Neco Pixel"
DOT = 100  # of one dot, in the units of the original


def standard(codec, first, second=range(0x40, 0xFF)):
    """Every character of a two-byte encoding, for these first bytes."""
    found = set()
    for a in first:
        for b in second:
            try:
                found |= {ord(c) for c in bytes([a, b]).decode(codec)}
            except UnicodeDecodeError:
                pass
    return found


def main(source):
    font = TTFont(source)
    wanted = standard("cp932", range(0x81, 0xFD))            # Japanese: kana, signs and 6,700 kanji
    wanted |= set(range(0xFF61, 0xFFA0)) | {0x301C, 0x30FB}  # narrow kana, and two signs Windows has under another number
    wanted |= {c for c in standard("euc_kr", range(0xB0, 0xC9)) if 0xAC00 <= c <= 0xD7A3}  # the 2,350 usual syllables of Korean
    wanted |= standard("gb2312", range(0xB0, 0xD8)) | standard("big5", range(0xA4, 0xC7))  # the usual Chinese ones, simplified and traditional
    options = Options()
    options.layout_features = []
    options.drop_tables += ["GPOS", "GSUB", "VORG", "vhea", "vmtx"]  # never set in columns
    options.name_IDs = []
    subset = Subsetter(options)
    subset.populate(unicodes=wanted)
    subset.subset(font)

    top = font["CFF "].cff.topDictIndex[0]
    glyphs, shapes = font.getGlyphSet(), top.CharStrings
    for name in font.getGlyphOrder():
        pen = T2CharStringPen(font["hmtx"][name][0] - top.Private.nominalWidthX, None)
        glyphs[name].draw(TransformPen(pen, (1, 0, 0, 1, 0, -DOT)))
        shapes[name] = pen.getCharString(top.Private, font["CFF "].cff.GlobalSubrs)

    size = 11 * DOT
    font["head"].unitsPerEm = size
    top.FontMatrix = [1 / size, 0, 0, 1 / size, 0, 0]
    font["CFF "].cff.fontNames = [NAME.replace(" ", "")]
    for key in ("FullName", "FamilyName"):
        setattr(top, key, NAME)
    line, os2 = font["hhea"], font["OS/2"]
    line.ascent = os2.sTypoAscender = os2.usWinAscent = 10 * DOT
    line.descent = os2.sTypoDescender = -2 * DOT
    os2.usWinDescent, line.lineGap, os2.sTypoLineGap = 2 * DOT, 0, 0
    names = font["name"]
    names.names = []
    for number, text in ((0, "Copyright (c) 2022, TakWolf (https://takwolf.com). A part of Fusion Pixel, with larger dots."), (1, NAME), (2, "Regular"),
                         (3, NAME + " 1"), (4, NAME), (5, "Version 1.0"), (6, NAME.replace(" ", "") + "-Regular"),
                         (13, "SIL Open Font License, Version 1.1"), (14, "https://openfontlicense.org")):
        names.setName(text, number, 3, 1, 0x409)
    target = Path(__file__).resolve().parent.parent / "fonts" / "NecoPixel.otf"
    font.flavor = None
    font.save(target)
    print(f"{target.name}: {len(font.getGlyphOrder())} letters, {target.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main(*sys.argv[1:])
