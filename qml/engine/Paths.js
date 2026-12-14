.pragma library

// Builds frame outlines (SVG paths). All vector: sharp at any scale.

function n(v) { return Math.round(v * 100) / 100; }

function rounded(x, y, w, h, r) {
    r = Math.max(0, Math.min(r, w / 2, h / 2));
    if (r < 0.5)
        return "M" + n(x) + " " + n(y) + " H" + n(x + w) + " V" + n(y + h) + " H" + n(x) + " Z";
    var a = " A" + n(r) + " " + n(r) + " 0 0 1 ";
    return "M" + n(x + r) + " " + n(y) +
        " H" + n(x + w - r) + a + n(x + w) + " " + n(y + r) +
        " V" + n(y + h - r) + a + n(x + w - r) + " " + n(y + h) +
        " H" + n(x + r) + a + n(x) + " " + n(y + h - r) +
        " V" + n(y + r) + a + n(x + r) + " " + n(y) + " Z";
}

function ellipse(x, y, w, h) {
    var rx = w / 2, ry = h / 2;
    return "M" + n(x) + " " + n(y + ry) +
        " A" + n(rx) + " " + n(ry) + " 0 1 1 " + n(x + w) + " " + n(y + ry) +
        " A" + n(rx) + " " + n(ry) + " 0 1 1 " + n(x) + " " + n(y + ry) + " Z";
}

// Rectangle with bumps pointing out: cloud (irregular) or scallop (regular).
function bumpy(x, y, w, h, bump, irregular) {
    bump = Math.max(3, Math.min(bump, w / 4, h / 4));
    var inset = irregular ? bump * 1.15 : bump;
    var X0 = x + inset, Y0 = y + inset, X1 = x + w - inset, Y1 = y + h - inset;
    var edges = [[X0, Y0, X1, Y0], [X1, Y0, X1, Y1], [X1, Y1, X0, Y1], [X0, Y1, X0, Y0]];
    var d = "M" + n(X0) + " " + n(Y0);
    for (var e = 0; e < 4; ++e) {
        var E = edges[e];
        var len = Math.hypot(E[2] - E[0], E[3] - E[1]);
        var count = Math.max(1, Math.round(len / (bump * 2)));
        var weights = [], total = 0;
        for (var i = 0; i < count; ++i) {
            var wgt = irregular ? 1 + 0.3 * Math.sin(i * 2.4 + e * 1.7) : 1;
            weights.push(wgt);
            total += wgt;
        }
        var acc = 0;
        for (i = 0; i < count; ++i) {
            acc += weights[i] / total;
            var px = E[0] + (E[2] - E[0]) * acc, py = E[1] + (E[3] - E[1]) * acc;
            var chord = len * weights[i] / total;
            var r = chord / 2 * (irregular ? 1.08 : 1.0);
            d += " A" + n(r) + " " + n(r) + " 0 0 1 " + n(px) + " " + n(py);
        }
    }
    return d + " Z";
}

function chamfer(x, y, w, h, c) {
    c = Math.max(0, Math.min(c, w / 2, h / 2));
    return "M" + n(x + c) + " " + n(y) + " H" + n(x + w - c) + " L" + n(x + w) + " " + n(y + c) +
        " V" + n(y + h - c) + " L" + n(x + w - c) + " " + n(y + h) + " H" + n(x + c) +
        " L" + n(x) + " " + n(y + h - c) + " V" + n(y + c) + " Z";
}

// Asymmetric cut corners + a notch on top, sci-fi HUD style.
function tech(x, y, w, h, c) {
    c = Math.max(4, Math.min(c, w / 3, h / 2));
    var s = c / 3, mid = x + w / 2, a = w * 0.14, notch = Math.min(c / 2.5, h / 6);
    return "M" + n(x + c) + " " + n(y) +
        " H" + n(mid - a - notch) + " L" + n(mid - a) + " " + n(y + notch) +
        " H" + n(mid + a) + " L" + n(mid + a + notch) + " " + n(y) +
        " H" + n(x + w - s) + " L" + n(x + w) + " " + n(y + s) +
        " V" + n(y + h - c) + " L" + n(x + w - c) + " " + n(y + h) +
        " H" + n(x + s) + " L" + n(x) + " " + n(y + h - s) +
        " V" + n(y + c) + " Z";
}

// Corner brackets (just the four corners): use with a border and no fill.
function brackets(x, y, w, h, len) {
    len = Math.max(4, Math.min(len, w / 2, h / 2));
    return "M" + n(x) + " " + n(y + len) + " V" + n(y) + " H" + n(x + len) +
        " M" + n(x + w - len) + " " + n(y) + " H" + n(x + w) + " V" + n(y + len) +
        " M" + n(x + w) + " " + n(y + h - len) + " V" + n(y + h) + " H" + n(x + w - len) +
        " M" + n(x + len) + " " + n(y + h) + " H" + n(x) + " V" + n(y + h - len);
}

// Stair-stepped corners, pixel-art style.
function pixel(x, y, w, h, s) {
    s = Math.max(1, Math.min(s, w / 5, h / 5));
    var X1 = x + w, Y1 = y + h;
    return "M" + n(x + 2 * s) + " " + n(y) + " H" + n(X1 - 2 * s) + " V" + n(y + s) + " H" + n(X1 - s) +
        " V" + n(y + 2 * s) + " H" + n(X1) + " V" + n(Y1 - 2 * s) + " H" + n(X1 - s) + " V" + n(Y1 - s) +
        " H" + n(X1 - 2 * s) + " V" + n(Y1) + " H" + n(x + 2 * s) + " V" + n(Y1 - s) + " H" + n(x + s) +
        " V" + n(Y1 - 2 * s) + " H" + n(x) + " V" + n(y + 2 * s) + " H" + n(x + s) + " V" + n(y + s) +
        " H" + n(x + 2 * s) + " Z";
}

function ticket(x, y, w, h, r, notchR) {
    r = Math.max(0, Math.min(r, w / 4, h / 4));
    notchR = Math.max(2, Math.min(notchR, h / 2 - r - 1));
    var cy = y + h / 2, a = " A" + n(r) + " " + n(r) + " 0 0 1 ", na = " A" + n(notchR) + " " + n(notchR) + " 0 0 0 ";
    return "M" + n(x + r) + " " + n(y) +
        " H" + n(x + w - r) + a + n(x + w) + " " + n(y + r) +
        " V" + n(cy - notchR) + na + n(x + w) + " " + n(cy + notchR) +
        " V" + n(y + h - r) + a + n(x + w - r) + " " + n(y + h) +
        " H" + n(x + r) + a + n(x) + " " + n(y + h - r) +
        " V" + n(cy + notchR) + na + n(x) + " " + n(cy - notchR) +
        " V" + n(y + r) + a + n(x + r) + " " + n(y) + " Z";
}

// Speech bubble with a little tail at the bottom.
function bubble(x, y, w, h, r, tail) {
    tail = Math.max(4, Math.min(tail, h / 3));
    var bodyH = h - tail;
    r = Math.max(0, Math.min(r, w / 2, bodyH / 2));
    var tx = x + Math.max(r + tail, w * 0.22), a = " A" + n(r) + " " + n(r) + " 0 0 1 ";
    return "M" + n(x + r) + " " + n(y) + " H" + n(x + w - r) + a + n(x + w) + " " + n(y + r) +
        " V" + n(y + bodyH - r) + a + n(x + w - r) + " " + n(y + bodyH) +
        " H" + n(tx + tail) + " L" + n(tx - tail * 0.35) + " " + n(y + h) + " L" + n(tx) + " " + n(y + bodyH) +
        " H" + n(x + r) + a + n(x) + " " + n(y + bodyH - r) + " V" + n(y + r) + a + n(x + r) + " " + n(y) + " Z";
}

function heart(x, y, w, h) {
    function P(px, py) { return n(x + px * w) + " " + n(y + py * h); }
    return "M" + P(0.5, 1) + " C" + P(0.1, 0.72) + " " + P(0, 0.5) + " " + P(0, 0.3) +
        " C" + P(0, 0.1) + " " + P(0.15, 0) + " " + P(0.29, 0) +
        " C" + P(0.4, 0) + " " + P(0.47, 0.07) + " " + P(0.5, 0.16) +
        " C" + P(0.53, 0.07) + " " + P(0.6, 0) + " " + P(0.71, 0) +
        " C" + P(0.85, 0) + " " + P(1, 0.1) + " " + P(1, 0.3) +
        " C" + P(1, 0.5) + " " + P(0.9, 0.72) + " " + P(0.5, 1) + " Z";
}

// Regular polygon (inner = 1) or star (inner < 1) inscribed in the box.
function star(x, y, w, h, points, inner) {
    points = Math.max(3, Math.min(64, Math.round(points)));
    var cx = x + w / 2, cy = y + h / 2, rx = w / 2, ry = h / 2;
    var steps = inner >= 1 ? points : points * 2, d = "";
    for (var i = 0; i < steps; ++i) {
        var k = inner >= 1 || i % 2 === 0 ? 1 : inner;
        var a = -Math.PI / 2 + i / steps * Math.PI * 2;
        d += (i === 0 ? "M" : " L") + n(cx + Math.cos(a) * rx * k) + " " + n(cy + Math.sin(a) * ry * k);
    }
    return d + " Z";
}

function wave(x, y, w, h, amp) {
    amp = Math.max(1, Math.min(amp / 2, h / 6));
    var wl = Math.max(12, amp * 6), steps = Math.max(8, Math.ceil(w / 4));
    var X0 = x, X1 = x + w, top = y + amp, bottom = y + h - amp;
    var d = "M" + n(X0) + " " + n(top);
    for (var i = 1; i <= steps; ++i) {
        var px = X0 + (X1 - X0) * i / steps;
        d += " L" + n(px) + " " + n(top + Math.sin((px - X0) / wl * Math.PI * 2) * amp);
    }
    d += " L" + n(X1) + " " + n(bottom);
    for (i = steps - 1; i >= 0; --i) {
        px = X0 + (X1 - X0) * i / steps;
        d += " L" + n(px) + " " + n(bottom - Math.sin((px - X0) / wl * Math.PI * 2) * amp);
    }
    return d + " Z";
}

// Organic blob; t (phase) and energy (bass) make it "breathe".
function blob(x, y, w, h, t, energy) {
    var cx = x + w / 2, cy = y + h / 2, count = 14, amp = 0.05 + energy * 0.09;
    var margin = 1 + amp + 0.04;
    var pts = [];
    for (var i = 0; i < count; ++i) {
        var a = i / count * Math.PI * 2;
        var k = 1 + amp * (Math.sin(a * 3 + t) * 0.5 + Math.sin(a * 5 - t * 1.3) * 0.3 + Math.sin(a * 2 + t * 0.7) * 0.2);
        pts.push([cx + Math.cos(a) * (w / 2 / margin) * k, cy + Math.sin(a) * (h / 2 / margin) * k]);
    }
    var d = "M" + n(pts[0][0]) + " " + n(pts[0][1]);
    for (i = 0; i < count; ++i) {
        var p0 = pts[(i - 1 + count) % count], p1 = pts[i], p2 = pts[(i + 1) % count], p3 = pts[(i + 2) % count];
        d += " C" + n(p1[0] + (p2[0] - p0[0]) / 6) + " " + n(p1[1] + (p2[1] - p0[1]) / 6) +
             " " + n(p2[0] - (p3[0] - p1[0]) / 6) + " " + n(p2[1] - (p3[1] - p1[1]) / 6) +
             " " + n(p2[0]) + " " + n(p2[1]);
    }
    return d + " Z";
}

var shapes = ["rounded", "rect", "pill", "circle", "cloud", "scallop", "wave", "blob", "chamfer", "tech",
              "brackets", "pixel", "ticket", "bubble", "heart", "star", "polygon"];

function frame(shape, w, h, o) {
    var s = (o.strokeWidth || 0) / 2;
    var x = s, y = s, W = Math.max(1, w - 2 * s), H = Math.max(1, h - 2 * s);
    switch (shape) {
    case "rect": return rounded(x, y, W, H, 0);
    case "pill": return rounded(x, y, W, H, H / 2);
    case "circle": return ellipse(x, y, W, H);
    case "cloud": return bumpy(x, y, W, H, o.bump, true);
    case "scallop": return bumpy(x, y, W, H, o.bump, false);
    case "chamfer": return chamfer(x, y, W, H, o.radius);
    case "tech": return tech(x, y, W, H, o.radius);
    case "brackets": return brackets(x, y, W, H, o.radius);
    case "pixel": return pixel(x, y, W, H, o.bump);
    case "ticket": return ticket(x, y, W, H, o.radius, o.bump);
    case "bubble": return bubble(x, y, W, H, o.radius, o.bump);
    case "heart": return heart(x, y, W, H);
    case "star": return star(x, y, W, H, o.sides || 5, o.inner === undefined ? 0.5 : o.inner);
    case "polygon": return star(x, y, W, H, o.sides || 6, 1);
    case "wave": return wave(x, y, W, H, o.bump);
    case "blob": return blob(x, y, W, H, o.t || 0, o.energy || 0);
    default: return rounded(x, y, W, H, o.radius);
    }
}

function flower() {
    var d = "", r = 4.2;
    for (var i = 0; i < 5; ++i) {
        var a = i / 5 * Math.PI * 2 - Math.PI / 2;
        var cx = 12 + Math.cos(a) * 5.6, cy = 12 + Math.sin(a) * 5.6;
        d += "M" + n(cx - r) + " " + n(cy) + " a" + r + " " + r + " 0 1 0 " + 2 * r + " 0 a" + r + " " + r + " 0 1 0 " + (-2 * r) + " 0 ";
    }
    return d + "M9 12 a3 3 0 1 0 6 0 a3 3 0 1 0 -6 0";
}

// Direction of a CSS-style linear gradient (0° = up, 90° = right, 180° = down).
function linearPoints(angle, w, h) {
    var a = angle * Math.PI / 180, dx = Math.sin(a), dy = -Math.cos(a);
    var half = Math.abs(w / 2 * dx) + Math.abs(h / 2 * dy);
    return { x1: w / 2 - dx * half, y1: h / 2 - dy * half, x2: w / 2 + dx * half, y2: h / 2 + dy * half };
}
