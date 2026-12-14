.pragma library

// Reads any SVG "d" (absolute and relative commands, short or long forms) and fits the shape
// to the element size. This is what lets ANY shape become a frame.

function parse(d) {
    var out = [], i = 0, len = d ? d.length : 0;
    var cx = 0, cy = 0, sx = 0, sy = 0, lastC = null, lastQ = null, cmd = "";
    var numRe = /^[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:[eE][-+]?\d+)?/;

    function skip() { while (i < len && (d[i] === " " || d[i] === "," || d[i] === "\n" || d[i] === "\t" || d[i] === "\r")) ++i; }
    function num() {
        skip();
        var m = numRe.exec(d.slice(i, i + 40));
        if (!m) return null;
        i += m[0].length;
        return parseFloat(m[0]);
    }
    function flag() {
        skip();
        if (d[i] === "0" || d[i] === "1") return d[i++] === "1" ? 1 : 0;
        return null;
    }
    function nums(k) {
        var r = [];
        for (var j = 0; j < k; ++j) { var v = num(); if (v === null) return null; r.push(v); }
        return r;
    }

    while (i < len) {
        skip();
        if (i >= len) break;
        if (/[MmLlHhVvCcSsQqTtAaZz]/.test(d[i])) cmd = d[i++];
        else if (!cmd) break;
        var rel = cmd !== cmd.toUpperCase(), C = cmd.toUpperCase(), a;
        var ox = rel ? cx : 0, oy = rel ? cy : 0;
        if (C === "Z") {
            out.push({ c: "Z", a: [] });
            cx = sx; cy = sy; lastC = lastQ = null;
            cmd = "";
            continue;
        }
        if (C === "M") {
            if (!(a = nums(2))) break;
            cx = a[0] + ox; cy = a[1] + oy; sx = cx; sy = cy;
            out.push({ c: "M", a: [cx, cy] });
            cmd = rel ? "l" : "L"; // following pairs become lines
            lastC = lastQ = null;
        } else if (C === "L") {
            if (!(a = nums(2))) break;
            cx = a[0] + ox; cy = a[1] + oy;
            out.push({ c: "L", a: [cx, cy] });
            lastC = lastQ = null;
        } else if (C === "H") {
            if (!(a = nums(1))) break;
            cx = a[0] + ox;
            out.push({ c: "L", a: [cx, cy] });
            lastC = lastQ = null;
        } else if (C === "V") {
            if (!(a = nums(1))) break;
            cy = a[0] + oy;
            out.push({ c: "L", a: [cx, cy] });
            lastC = lastQ = null;
        } else if (C === "C" || C === "S") {
            var x1, y1;
            if (C === "C") {
                if (!(a = nums(6))) break;
                x1 = a[0] + ox; y1 = a[1] + oy; a = a.slice(2);
            } else {
                if (!(a = nums(4))) break;
                x1 = lastC ? 2 * cx - lastC[0] : cx; y1 = lastC ? 2 * cy - lastC[1] : cy;
            }
            var x2 = a[0] + ox, y2 = a[1] + oy;
            cx = a[2] + ox; cy = a[3] + oy;
            out.push({ c: "C", a: [x1, y1, x2, y2, cx, cy] });
            lastC = [x2, y2]; lastQ = null;
        } else if (C === "Q" || C === "T") {
            var qx, qy;
            if (C === "Q") {
                if (!(a = nums(4))) break;
                qx = a[0] + ox; qy = a[1] + oy; a = a.slice(2);
            } else {
                if (!(a = nums(2))) break;
                qx = lastQ ? 2 * cx - lastQ[0] : cx; qy = lastQ ? 2 * cy - lastQ[1] : cy;
            }
            cx = a[0] + ox; cy = a[1] + oy;
            out.push({ c: "Q", a: [qx, qy, cx, cy] });
            lastQ = [qx, qy]; lastC = null;
        } else if (C === "A") {
            var rx = num(), ry = num(), rot = num(), laf = flag(), sf = flag(), ex = num(), ey = num();
            if (rx === null || ry === null || rot === null || laf === null || sf === null || ex === null || ey === null) break;
            cx = ex + ox; cy = ey + oy;
            out.push({ c: "A", a: [Math.abs(rx), Math.abs(ry), rot, laf, sf, cx, cy] });
            lastC = lastQ = null;
        }
    }
    return out;
}

function bounds(cmds) {
    var x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    function add(x, y) { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y); }
    for (var i = 0; i < cmds.length; ++i) {
        var c = cmds[i], a = c.a;
        if (c.c === "A") { add(a[5] - a[0], a[6] - a[1]); add(a[5] + a[0], a[6] + a[1]); }
        else for (var j = 0; j + 1 < a.length; j += 2) add(a[j], a[j + 1]);
    }
    if (!isFinite(x0)) return { x: 0, y: 0, w: 1, h: 1 };
    return { x: x0, y: y0, w: Math.max(1e-6, x1 - x0), h: Math.max(1e-6, y1 - y0) };
}

function parseViewBox(vb) {
    if (!vb) return null;
    var p = String(vb).trim().split(/[\s,]+/).map(Number);
    if (p.length !== 4 || p.some(isNaN) || p[2] <= 0 || p[3] <= 0) return null;
    return { x: p[0], y: p[1], w: p[2], h: p[3] };
}

var _cache = {};

// Fits the path into (w × h), with an `inset` margin (half the border) and optional aspect ratio.
function fit(d, viewBox, w, h, keepAspect, inset) {
    if (!d) return "";
    var cmds = _cache[d];
    if (!cmds) {
        cmds = parse(d);
        _cache[d] = cmds;
    }
    if (!cmds.length) return "";
    var box = parseViewBox(viewBox) || bounds(cmds);
    inset = inset || 0;
    var W = Math.max(1, w - 2 * inset), H = Math.max(1, h - 2 * inset);
    var kx = W / box.w, ky = H / box.h, ox = inset, oy = inset;
    if (keepAspect) {
        var k = Math.min(kx, ky);
        ox += (W - box.w * k) / 2;
        oy += (H - box.h * k) / 2;
        kx = ky = k;
    }
    function X(v) { return Math.round(((v - box.x) * kx + ox) * 100) / 100; }
    function Y(v) { return Math.round(((v - box.y) * ky + oy) * 100) / 100; }
    var s = [];
    for (var i = 0; i < cmds.length; ++i) {
        var c = cmds[i], a = c.a;
        switch (c.c) {
        case "M": case "L": s.push(c.c + X(a[0]) + " " + Y(a[1])); break;
        case "C": s.push("C" + X(a[0]) + " " + Y(a[1]) + " " + X(a[2]) + " " + Y(a[3]) + " " + X(a[4]) + " " + Y(a[5])); break;
        case "Q": s.push("Q" + X(a[0]) + " " + Y(a[1]) + " " + X(a[2]) + " " + Y(a[3])); break;
        case "A": s.push("A" + Math.round(a[0] * kx * 100) / 100 + " " + Math.round(a[1] * ky * 100) / 100 + " " + a[2] + " " + a[3] + " " + a[4] + " " + X(a[5]) + " " + Y(a[6])); break;
        case "Z": s.push("Z"); break;
        }
    }
    return s.join(" ");
}
