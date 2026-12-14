.pragma library

// Builds frame outlines (SVG paths). All vector: sharp at any scale.

function n(v) { return Math.round(v * 100) / 100; }

// Corner radii [top-left, top-right, bottom-right, bottom-left] for a w×h box: one radius for all
// corners, or one per corner. Like CSS, radii that don't fit are scaled down together.
function corners(radius, list, w, h) {
    var r = list && list.length === 4 ? list.slice() : [radius, radius, radius, radius];
    for (var i = 0; i < 4; ++i)
        r[i] = Math.max(0, Number(r[i]) || 0);
    var f = Math.min(1, w / Math.max(1e-6, r[0] + r[1]), w / Math.max(1e-6, r[3] + r[2]),
                     h / Math.max(1e-6, r[0] + r[3]), h / Math.max(1e-6, r[1] + r[2]));
    return [r[0] * f, r[1] * f, r[2] * f, r[3] * f];
}

// Rectangle with rounded corners: `r` is one radius or [tl, tr, br, bl].
function rounded(x, y, w, h, r) {
    var c = corners(typeof r === "number" ? r : 0, typeof r === "number" ? null : r, w, h);
    function arc(rad, ex, ey) { return rad < 0.5 ? " L" + n(ex) + " " + n(ey) : " A" + n(rad) + " " + n(rad) + " 0 0 1 " + n(ex) + " " + n(ey); }
    return "M" + n(x + c[0]) + " " + n(y) +
        " H" + n(x + w - c[1]) + arc(c[1], x + w, y + c[1]) +
        " V" + n(y + h - c[2]) + arc(c[2], x + w - c[2], y + h) +
        " H" + n(x + c[3]) + arc(c[3], x, y + h - c[3]) +
        " V" + n(y + c[0]) + arc(c[0], x + c[0], y) + " Z";
}

// Superellipse ("squircle"): the soft, continuous corners of app icons.
function squircle(x, y, w, h, exponent) {
    var e = 2 / Math.max(2.2, exponent || 4.5), cx = x + w / 2, cy = y + h / 2, d = "";
    for (var i = 0; i < 96; ++i) {
        var a = i / 96 * Math.PI * 2, c = Math.cos(a), s = Math.sin(a);
        var px = cx + Math.sign(c) * Math.pow(Math.abs(c), e) * w / 2;
        var py = cy + Math.sign(s) * Math.pow(Math.abs(s), e) * h / 2;
        d += (i === 0 ? "M" : " L") + n(px) + " " + n(py);
    }
    return d + " Z";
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

// ---- Organic shapes that really change with the music ----
// Each form is an outline radius (1 = touches the box) for an angle; shapes morph by blending
// two forms, and the music deforms the outline with waves whose strength follows the spectrum
// (bass bends it in big, slow lobes, treble adds small fast ripples).
var forms = {
    circle: function (a) { return 1; },
    squircle: function (a) { var c = Math.abs(Math.cos(a)), s = Math.abs(Math.sin(a)); return Math.pow(Math.pow(c, 4) + Math.pow(s, 4), -0.25); },
    flower: function (a) { return 0.8 + 0.2 * Math.cos(6 * a); },
    star: function (a) { return 0.6 + 0.4 * Math.pow(0.5 + 0.5 * Math.cos(5 * (a + Math.PI / 2)), 2.2); },
    triangle: function (a) { return 0.78 + 0.22 * Math.cos(3 * (a + Math.PI / 2)); },
    blob: function (a) { return 1 + 0.09 * Math.sin(3 * a + 1) + 0.06 * Math.sin(5 * a + 2) + 0.04 * Math.sin(2 * a + 4); },
    cloud: function (a) { return 0.86 + 0.14 * Math.pow(Math.abs(Math.cos(4 * a)), 0.6); },
    gear: function (a) { return 0.84 + 0.16 * Math.max(-0.4, Math.min(0.4, Math.cos(10 * a))) / 0.4; }
};
var morphSets = {
    soft: ["circle", "squircle", "blob"],
    floral: ["circle", "flower", "star", "flower"],
    geometric: ["squircle", "triangle", "star", "circle"],
    bubbly: ["blob", "cloud", "flower", "circle"],
    techno: ["gear", "squircle", "star", "triangle"]
};
var _fit = {};
function formFit(name) { // how far the form reaches, so it can be scaled to fill the box exactly
    if (_fit[name] === undefined) {
        var m = 0;
        for (var i = 0; i < 360; ++i) {
            var a = i / 360 * Math.PI * 2, r = forms[name](a);
            m = Math.max(m, Math.abs(Math.cos(a)) * r, Math.abs(Math.sin(a)) * r);
        }
        _fit[name] = m;
    }
    return _fit[name];
}

// o: { from, to, mix (0..1), t (phase), energy ([8] 0..1), wobble (0..1), punch (bass 0..1) }
// Every wave runs at a multiple of t/10 (0.7, 1.1, 1.3…): with t looping over 0..20π the
// motion repeats seamlessly.
function organic(x, y, w, h, o) {
    var A = forms[o.from] ? o.from : "circle", B = forms[o.to] ? o.to : A;
    var k = Math.max(0, Math.min(1, o.mix || 0));
    k = k * k * (3 - 2 * k); // smoothstep: soft start and landing
    var fa = 1 / formFit(A), fb = 1 / formFit(B);
    var e = o.energy || [], wob = o.wobble || 0, t = o.t || 0;
    function en(i) { return Math.min(1, e[i] || 0); }
    // Wave strengths per harmonic: low harmonics follow the bass, high ones the treble.
    var harm = [[2, en(0), 0.7], [3, en(1), -1.1], [4, en(2), 1.3], [5, en(3), -0.9], [6, (en(4) + en(5)) / 2, 1.7], [8, (en(6) + en(7)) / 2, -2.1]];
    var reach = 1 + wob * 0.24 + (o.punch || 0) * 0.08; // room kept for the deformation
    var cx = x + w / 2, cy = y + h / 2, count = 72, pts = [];
    for (var i = 0; i < count; ++i) {
        var a = i / count * Math.PI * 2;
        var r = forms[A](a) * fa * (1 - k) + forms[B](a) * fb * k;
        var dv = 0;
        for (var j = 0; j < harm.length; ++j)
            dv += Math.sin(harm[j][0] * a + t * harm[j][2] + j * 1.3) * (0.012 + harm[j][1] * 0.075);
        r *= (1 + wob * dv * 1.6) * (1 + (o.punch || 0) * 0.08) / reach;
        pts.push([Math.cos(a) * r, Math.sin(a) * r]);
    }
    // Smooth curve through the points, then a limiter: on the loudest peaks the whole shape
    // shrinks a touch instead of spilling out of its box (control points included).
    var segs = [], m = 1;
    for (i = 0; i < count; ++i) {
        var p0 = pts[(i - 1 + count) % count], p1 = pts[i], p2 = pts[(i + 1) % count], p3 = pts[(i + 2) % count];
        var seg = [[p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6], [p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6], p2];
        for (var q = 0; q < 3; ++q)
            m = Math.max(m, Math.abs(seg[q][0]), Math.abs(seg[q][1]));
        segs.push(seg);
    }
    function X(p) { return n(cx + p[0] / m * w / 2); }
    function Y(p) { return n(cy + p[1] / m * h / 2); }
    var d = "M" + X(pts[0]) + " " + Y(pts[0]);
    for (i = 0; i < count; ++i)
        d += " C" + X(segs[i][0]) + " " + Y(segs[i][0]) + " " + X(segs[i][1]) + " " + Y(segs[i][1]) + " " + X(segs[i][2]) + " " + Y(segs[i][2]);
    return d + " Z";
}

function smoothClosed(pts) {
    var count = pts.length, d = "M" + n(pts[0][0]) + " " + n(pts[0][1]);
    for (var i = 0; i < count; ++i) {
        var p0 = pts[(i - 1 + count) % count], p1 = pts[i], p2 = pts[(i + 1) % count], p3 = pts[(i + 2) % count];
        d += " C" + n(p1[0] + (p2[0] - p0[0]) / 6) + " " + n(p1[1] + (p2[1] - p0[1]) / 6) +
             " " + n(p2[0] - (p3[0] - p1[0]) / 6) + " " + n(p2[1] - (p3[1] - p1[1]) / 6) +
             " " + n(p2[0]) + " " + n(p2[1]);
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

var shapes = ["rect", "circle", "squircle", "cloud", "scallop", "wave", "blob", "morph", "chamfer", "tech",
              "brackets", "pixel", "ticket", "bubble", "heart", "star", "polygon"];

function frame(shape, w, h, o) {
    var s = (o.strokeWidth || 0) / 2;
    var x = s, y = s, W = Math.max(1, w - 2 * s), H = Math.max(1, h - 2 * s);
    switch (shape) {
    case "rect": return rounded(x, y, W, H, o.corners && o.corners.length === 4 ? o.corners : (o.radius || 0));
    case "rounded": return rounded(x, y, W, H, o.radius || 0); // before format 2
    case "pill": return rounded(x, y, W, H, H / 2);           // before format 2
    case "squircle": return squircle(x, y, W, H, o.exponent);
    case "morph": return organic(x, y, W, H, o.organic || {});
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
    case "blob": return o.organic ? organic(x, y, W, H, o.organic) : blob(x, y, W, H, o.t || 0, o.energy || 0);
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
