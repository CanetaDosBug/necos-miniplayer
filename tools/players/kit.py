"""What the built-in players are made with: elements, pictures and the few things they share.

A player is a Python file with one call to player(): a canvas (in pixels at normal size) and a list
of layers, from the bottom to the top. Pictures live in art/<player>/ and travel inside the .neco.
"""
import base64
import os

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art")
MIME = {".webp": "image/webp", ".png": "image/png", ".jpg": "image/jpeg", ".svg": "image/svg+xml", ".gif": "image/gif",
        ".ttf": "font/ttf", ".otf": "font/otf"}
AUTHOR = "Neco's Miniplayer"

# Everything an element has besides its own properties.
META = ("fx", "react", "anim", "follow", "show", "click", "rotation", "opacity", "pin", "hideBelowW", "hideBelowH")


def element(kind, name, x, y, w, h, props):
    o = {k: props.pop(k) for k in list(props) if k in META and not (k == "react" and not isinstance(props[k], dict))}

    def n(v):  # whole pixels stay whole numbers; halves are allowed where the art needs them
        return int(v) if float(v).is_integer() else round(float(v), 2)

    el = {"type": kind, "name": name, "x": n(x), "y": n(y), "w": n(w), "h": n(h),
          "rotation": o.get("rotation", 0), "opacity": o.get("opacity", 1), "visible": True, "props": props,
          "fx": o.get("fx") or {}, "react": o.get("react") or {}, "anim": o.get("anim") or {},
          "show": o.get("show", "always"), "click": o.get("click", "none")}
    for k in ("follow", "pin", "hideBelowW", "hideBelowH"):
        if o.get(k):
            el[k] = o[k]
    return el


def _maker(kind):
    return lambda name, x, y, w, h, **p: element(kind, name, x, y, w, h, p)


frame, cover, progress, spectrum, lyrics = map(_maker, ["frame", "cover", "progress", "visualizer", "lyrics"])


def text(name, x, y, w, h, what, **p):
    return element("text", name, x, y, w, h, dict(p, text=what))


def picture(name, x, y, w, h, src, **p):
    """A picture from the player's own art ("shell" → art/<player>/shell.webp)."""
    return element("sticker", name, x, y, w, h, dict(p, src="asset:" + src))


def button(name, x, y, w, h, action, **p):
    return element("button", name, x, y, w, h, dict(p, action=action))


def volume(name, x, y, w, h, **p):
    return element("volume", name, x, y, w, h, p)


def transport(x, y, color, size=32, play=None, gap=0, icon=0.5, show="always", play_icon=None, **p):
    """Previous, play / pause, next in a row that starts at (x, y): plain symbols, big click areas."""
    play = play or size
    out, at = [], x
    for name, action, s in (("Previous", "previous", size), ("Play / pause", "playpause", play), ("Next", "next", size)):
        out.append(button(name, at, y + (max(size, play) - s) / 2, s, s, action, style="plain", color=color, show=show,
                          iconScale=(play_icon or icon) if action == "playpause" else icon, **p))
        at += s + gap
    return out


def art(player_id, name):
    """A picture of the player as the data: URI a .neco keeps its images in."""
    for ext, mime in MIME.items():
        path = os.path.join(ART, player_id, name + ext)
        if os.path.exists(path):
            with open(path, "rb") as f:
                return "data:%s;base64,%s" % (mime, base64.b64encode(f.read()).decode())
    raise FileNotFoundError("no picture %r in art/%s" % (name, player_id))


def _refs(node):
    if isinstance(node, dict):
        for v in node.values():
            yield from _refs(v)
    elif isinstance(node, list):
        for v in node:
            yield from _refs(v)
    elif isinstance(node, str) and node.startswith("asset:"):
        yield node[6:]


FAMILIES = ("everyday", "hifi", "paper", "screens", "lyrics", "stream")     # the shelves of the gallery


def player(id_, name, description, tags, w, h, elements, window=None, sample=0):
    """`tags`: the shelf it stands on. `sample`: which of the sample songs it shows in the gallery
    (see qml/engine/Samples.js)."""
    assert len(tags) == 1 and tags[0] in FAMILIES, "%s: one of %s, not %s" % (id_, FAMILIES, tags)
    flat = []
    for e in elements:
        flat.extend(e if isinstance(e, list) else [e])
    meta = {"name": name, "author": AUTHOR, "description": description, "tags": tags}
    if sample:
        meta["sample"] = sample
    data = {"format": "necos-miniplayer-skin", "version": 3, "meta": meta, "canvas": {"width": w, "height": h},
            "assets": {n: art(id_, n) for n in sorted(set(_refs(flat)))}, "elements": flat}
    if window:
        data["window"] = dict(window)
    return id_, data


# How a player takes being resized.
WHOLE = {"resize": "scale"}                       # an object: it grows and shrinks as one piece


def free(min_w, min_h=0, max_w=0, max_h=0):
    """A panel that stretches; its layers say where they hold on (pin)."""
    return {k: v for k, v in dict(resize="free", minWidth=min_w, minHeight=min_h, maxWidth=max_w, maxHeight=max_h).items() if v}


# Where a layer holds on when a panel stretches.
FILL = {"h": "stretch", "v": "stretch"}
WIDE = {"h": "stretch", "v": "center"}
LEFT = {"h": "left", "v": "center"}
RIGHT = {"h": "right", "v": "center"}
MIDDLE = {"h": "center", "v": "center"}
TOP = {"h": "stretch", "v": "top"}
BOTTOM = {"h": "stretch", "v": "bottom"}
