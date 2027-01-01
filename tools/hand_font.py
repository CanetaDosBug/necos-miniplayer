#!/usr/bin/env python3
"""fonts/NecoHand.ttf: a ballpoint on paper.

Reenie Beanie (OFL) with larger letters in the same size, a stroke that also shows on a screen without many pixels, and
the letters it does not have: Turkish, Romanian and Vietnamese ones, put together from its own parts, and the Cyrillic of
Caveat (OFL). Its licence asks for another name.

    python3 tools/hand_font.py ReenieBeanie.ttf Caveat[wght].ttf fonts/NecoHand.ttf
"""
import math
import sys

from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import Glyph, GlyphComponent, GlyphCoordinates
from fontTools.varLib.instancer import instantiateVariableFont

EM = 1000
LARGER = 1.30        # its small letters are half as tall as those of other fonts
STROKE = 9           # added on each side of the line, in units of the new font


def thicker(points, ends, by):
    """Every point of an outline moved away from the ink."""
    out, start = [], 0
    for end in ends:
        ring = points[start:end + 1]
        n = len(ring)
        for i, (x, y) in enumerate(ring):
            j = i - 1
            while ring[j % n] == (x, y) and j > i - n:
                j -= 1
            k = i + 1
            while ring[k % n] == (x, y) and k < i + n:
                k += 1
            ax, ay, bx, by_ = x - ring[j % n][0], y - ring[j % n][1], ring[k % n][0] - x, ring[k % n][1] - y
            la, lb = math.hypot(ax, ay) or 1, math.hypot(bx, by_) or 1
            nx, ny = -ay / la - by_ / lb, ax / la + bx / lb
            turn = 1 + (ax * bx + ay * by_) / (la * lb)
            f = by / max(turn, .5)
            out.append((round(x + nx * f), round(y + ny * f)))
        start = end + 1
    return out


def outline(glyphs, name, scale, by):
    pen = TTGlyphPen(None)
    record = DecomposingRecordingPen(glyphs)
    glyphs[name].draw(record)
    record.replay(TransformPen(pen, (scale, 0, 0, scale, 0, 0)))
    g = pen.glyph(dropImpliedOnCurves=True)
    if g.numberOfContours > 0 and by:
        g.coordinates = GlyphCoordinates(thicker(list(g.coordinates), g.endPtsOfContours, by))
    return g


def main(latin, cyrillic, out):
    font = TTFont(latin)
    scale = LARGER * EM / font["head"].unitsPerEm
    source, cmap, widths = font.getGlyphSet(), font.getBestCmap(), font["hmtx"].metrics
    order, glyphs, metrics, codes = [".notdef"], {}, {}, {}
    glyphs[".notdef"], metrics[".notdef"] = TTGlyphPen(None).glyph(), (round(350 * scale), 0)

    def add(name, glyph, width, code=None):
        if name not in glyphs:
            order.append(name)
        glyphs[name], metrics[name] = glyph, (round(width), 0)
        if code is not None:
            codes[code] = name

    for code, name in sorted(cmap.items()):
        if code in range(0x2190, 0x2300) and code != 0x2212 or code in (0x25CA, 0x0394, 0x03A9, 0x03C0):
            continue                                                    # (signs of mathematics)
        add(name, outline(source, name, scale, STROKE), widths[name][0] * scale, code)

    glyf = font["glyf"]
    glyf.glyphs, glyf.glyphOrder = glyphs, order

    def bounds(name):
        glyphs[name].recalcBounds(glyf)
        g = glyphs[name]
        return (g.xMin, g.yMin, g.xMax, g.yMax) if g.numberOfContours else (0, 0, 0, 0)

    def put(name, code, base, *marks):
        """base with marks: (glyph, x of its middle, y of its foot, scale)."""
        g = Glyph()
        g.numberOfContours, g.components = -1, []
        for part, dx, dy, s in [(base, 0, 0, 1)] + list(marks):
            c = GlyphComponent()
            c.glyphName, c.x, c.y, c.flags = part, round(dx), round(dy), 0x4 | 0x2
            if s != 1:
                c.transform = [[s, 0], [0, s]] if not isinstance(s, tuple) else [[s[0], 0], [0, s[1]]]
            g.components.append(c)
        add(name, g, metrics[base][0], code)

    def above(base, mark, gap=40, s=1, shift=0, over=None):
        """Where a mark goes over a letter."""
        sx, sy = s if isinstance(s, tuple) else (s, s)
        bx0, _, bx1, by1 = bounds(over or base)
        mx0, my0, mx1, _ = bounds(mark)
        return mark, (bx0 + bx1) / 2 + shift - sx * (mx0 + mx1) / 2, by1 + gap - sy * my0, s

    def below(base, mark, gap=45, s=1, shift=0):
        bx0, by0, bx1, _ = bounds(base)
        sx, sy = s if isinstance(s, tuple) else (s, s)
        mx0, _, mx1, my1 = bounds(mark)
        return mark, (bx0 + bx1) / 2 + shift - sx * (mx0 + mx1) / 2, min(by0, 0) - gap - sy * my1, s

    name_of = lambda ch: codes[ord(ch)]
    acute, grave, tilde, hat, breve, dot, comma, cedilla = (name_of(c) for c in "\u00b4`\u02dc\u02c6\u02d8\u02d9,\u00b8")

    # a hook for the Vietnamese question tone: the top of the question mark would be too wide, so a small open curl
    pen = TTGlyphPen(None)
    curl = [(0, 96), (52, 128), (88, 96), (84, 62), (44, 40), (40, 0)]
    w = 2 * STROKE + 17
    left, right = [], []
    for i, (x, y) in enumerate(curl):
        x0, y0 = curl[max(i - 1, 0)]
        x1, y1 = curl[min(i + 1, len(curl) - 1)]
        l = math.hypot(x1 - x0, y1 - y0)
        left.append((round(x - (y1 - y0) / l * w / 2), round(y + (x1 - x0) / l * w / 2)))
        right.append((round(x + (y1 - y0) / l * w / 2), round(y - (x1 - x0) / l * w / 2)))
    ring = left + right[::-1]
    pen.moveTo(((ring[0][0] + ring[-1][0]) // 2, (ring[0][1] + ring[-1][1]) // 2))
    pen.qCurveTo(*ring, ((ring[0][0] + ring[-1][0]) // 2, (ring[0][1] + ring[-1][1]) // 2))
    pen.closePath()
    add("hook.tone", pen.glyph(), 100)
    HOOK = "hook.tone"

    def compose(ch, base, *marks):
        if ord(ch) not in codes:
            put("uni%04X" % ord(ch), ord(ch), base, *marks)

    for ch, base in zip("ŞşȚțȘș", "SsTtSs"):
        b = name_of(base)
        if ch in "Şş":
            compose(ch, b, below(b, cedilla, gap=-6))
        else:
            compose(ch, b, below(b, comma, gap=28, s=.8, shift={"Ț": -70, "ț": -15}.get(ch, 0)))
    for ch, base in zip("Ğğ", "Gg"):
        compose(ch, name_of(base), above(name_of(base), breve))
    compose("İ", name_of("I"), above(name_of("I"), dot))
    compose("ẞ", name_of("ß"))

    # Vietnamese: letters with a horn first, then the five tones over (or under) every vowel
    quote = name_of("’")
    for ch, base in zip("ƠơƯư", "OoUu"):
        b = name_of(base)
        x0, _, x1, y1 = bounds(b)
        qx0, qy0, qx1, qy1 = bounds(quote)
        s = .70
        compose(ch, b, (quote, x1 - s * qx0 - (34 if ch in "Ơơ" else 22), y1 - s * (qy0 + (qy1 - qy0) * .58), s))
    vowels = "AaĂăÂâEeÊêIiOoÔôƠơUuƯưYy"
    from unicodedata import normalize
    for v in vowels:
        for tone, mark in (("\u0300", grave), ("\u0301", acute), ("\u0303", tilde), ("\u0309", HOOK), ("\u0323", dot)):
            ch = normalize("NFC", v + tone)
            if len(ch) != 1 or ord(ch) in codes:
                continue
            b = name_of(v)
            plain = name_of(normalize("NFD", v)[0])
            if tone == "\u0323":
                compose(ch, b, below(b, mark))
            elif v in "ÂâÊêÔôĂă":
                side = 0 if v in "Ăă" else {"\u0300": -70, "\u0301": 80, "\u0303": 0, "\u0309": 95}[tone]
                lower = 0 if side == 0 else -75
                compose(ch, b, above(b, mark, gap=22 + lower, s=.82, shift=side))
            else:
                target = name_of("ı") if v == "i" else b
                compose(ch, target, above(plain if v != "i" else target, mark, gap=40 if v != "i" else 60))
    compose("₫", name_of("đ"))

    # ---- Cyrillic
    other = instantiateVariableFont(TTFont(cyrillic), {"wght": 460})
    height = lambda f, ch: f["glyf"][f.getBestCmap()[ord(ch)]].yMax
    ratio = bounds(name_of("x"))[3] / height(other, "х") * .97
    source2, cmap2, widths2 = other.getGlyphSet(), other.getBestCmap(), other["hmtx"].metrics
    for code in list(range(0x400, 0x460)) + [0x490, 0x491, 0x2116, 0x20BD, 0x20B4]:
        if code in cmap2 and code not in codes:
            add("cyr%04X" % code, outline(source2, cmap2[code], ratio, 0), widths2[cmap2[code]][0] * ratio, code)

    # ---- one font out of it
    for t in ("LTSH", "VDMX", "hdmx", "fpgm", "prep", "cvt ", "gasp", "kern", "DSIG"):
        if t in font:
            del font[t]
    for g in glyphs.values():
        if hasattr(g, "program"):
            g.program.fromBytecode(b"")
    for n in order:
        x0 = bounds(n)[0]
        metrics[n] = (metrics[n][0], x0)
    font.setGlyphOrder(order)
    font["hmtx"].metrics = metrics
    font["head"].unitsPerEm = EM
    for sub in font["cmap"].tables:
        sub.cmap = dict(codes)
    font["cmap"].tables = [t for t in font["cmap"].tables if t.platformID in (0, 3)]
    h, o = font["hhea"], font["OS/2"]
    h.ascent, h.descent, h.lineGap = 900, -300, 0
    o.sTypoAscender, o.sTypoDescender, o.sTypoLineGap, o.usWinAscent, o.usWinDescent = 900, -300, 0, 1150, 420
    o.version, o.sxHeight, o.sCapHeight = max(o.version, 2), round(bounds(name_of("x"))[3]), round(bounds(name_of("H"))[3])
    o.recalcUnicodeRanges(font)
    o.achVendID = "NECO"
    names = font["name"]
    mine = {1: "Neco Hand", 2: "Regular", 3: "Neco Hand 1.0", 4: "Neco Hand", 5: "Version 1.0", 6: "NecoHand-Regular",
            0: "Copyright (c) 2010 Typeco. Cyrillic: Copyright 2014 The Caveat Project Authors. Changes: 2027 Neco's Miniplayer.",
            13: "This Font Software is licensed under the SIL Open Font License, Version 1.1.", 14: "https://openfontlicense.org"}
    names.names = []
    for i, s in mine.items():
        names.setName(s, i, 3, 1, 0x409)
    font["post"].formatType = 3.0
    font.recalcBBoxes = True
    font.save(out)
    print(out, len(order), "glyphs")


if __name__ == "__main__":
    main(*sys.argv[1:4])
