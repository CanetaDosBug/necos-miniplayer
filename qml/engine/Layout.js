.pragma library

// Resizable players: where an element goes when the player is bigger or smaller than the size
// it was designed at. Each axis has a constraint, like in Figma:
//   left/top: stays put    right/bottom: follows that edge    center: stays centered
//   stretch: grows with the player    scale: moves and grows proportionally

function axis(pos, size, total, total2, mode) {
    var d = total2 - total;
    switch (mode) {
    case "right":
    case "bottom":
        return [pos + d, size];
    case "stretch":
        return [pos, Math.max(1, size + d)];
    case "center":
        return [pos + d / 2, size];
    case "scale":
        var k = total2 / Math.max(1, total);
        return [pos * k, Math.max(1, size * k)];
    default:
        return [pos, size];
    }
}

// el: element; W×H: designed size; W2×H2: current size.
function place(el, W, H, W2, H2) {
    if (!el)
        return { x: 0, y: 0, w: 0, h: 0 };
    if (W2 === W && H2 === H)
        return { x: el.x, y: el.y, w: el.w, h: el.h };
    var pin = el.pin || {};
    var hx = axis(el.x, el.w, W, W2, pin.h || "left");
    var vy = axis(el.y, el.h, H, H2, pin.v || "top");
    return { x: hx[0], y: vy[0], w: hx[1], h: vy[1] };
}

// Texture pixels per unit for something w × h drawn k times bigger. Zoomed in a lot (the editor
// goes up to 800 %), a large layer would ask for hundreds of megabytes: it stops at the pixels of
// a 4K screen (32 MB) and only gets softer.
function textureScale(k, w, h) {
    return Math.min(k, 8192 / Math.max(1, w, h), Math.sqrt(3840 * 2160 / Math.max(1, w * h)));
}

// The player's resize settings with sensible limits filled in.
function resizeInfo(skin) {
    var c = skin && skin.canvas ? skin.canvas : { width: 360, height: 140 };
    var w = skin && skin.window ? skin.window : {};
    var mode = w.resize === "scale" || w.resize === "free" ? w.resize : "fixed";
    return {
        mode: mode,
        width: c.width, height: c.height,
        minWidth: Math.max(40, w.minWidth || Math.round(c.width * (mode === "scale" ? 0.6 : 0.7))),
        maxWidth: Math.max(40, w.maxWidth || Math.round(c.width * 2.5)),
        minHeight: Math.max(40, w.minHeight || Math.round(c.height * (mode === "scale" ? 0.6 : 0.7))),
        maxHeight: Math.max(40, w.maxHeight || Math.round(c.height * 2.5))
    };
}

// Clamp a requested size to the player's limits ([width, height] for free, width for scale).
function clampSize(info, w, h) {
    if (info.mode === "scale") {
        var k = Math.max(info.minWidth / info.width, Math.min(info.maxWidth / info.width, w / info.width));
        return [Math.round(info.width * k), Math.round(info.height * k)];
    }
    if (info.mode === "free")
        return [Math.round(Math.max(info.minWidth, Math.min(info.maxWidth, w))), Math.round(Math.max(info.minHeight, Math.min(info.maxHeight, h)))];
    return [info.width, info.height];
}
