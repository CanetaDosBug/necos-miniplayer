.pragma library

// How the players stand on the shelves of the gallery.

// The shelves, in order: the family a player belongs to is its first tag.
var families = [
    ["everyday", QT_TR_NOOP("Everyday")], ["hifi", QT_TR_NOOP("Hi-fi")], ["paper", QT_TR_NOOP("Paper and pictures")],
    ["screens", QT_TR_NOOP("Screens")], ["lyrics", QT_TR_NOOP("Lyrics")], ["stream", QT_TR_NOOP("Streaming")]
];

// What one types finds a name whatever its capitals and accents.
function plain(text) { return String(text || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, ""); }

// Lengths on the shelf are multiples of 4, so that a picture falls on whole pixels of the screen
// at 125, 150 and 175 % too (anything between two pixels would blur it).
function whole(length) { return Math.ceil(length / 4 - 0.001) * 4; }

// Fills rows `column` wide. items: [{ w, h, … }], in the order kept inside a row. Either the widest
// players go first, so that rows end full, or the tallest, so that they stand together and leave no
// hole above low ones: whichever takes less room. The shelf begins with its first player; what is
// left over, a short row, comes last (unless that player is in it).
function fill(items, column, gap) {
    var first = function (row) { return Math.min.apply(null, row.map(function (entry) { return entry.i; })); };
    var height = function (rows) {
        return rows.reduce(function (sum, row) { return sum + Math.max.apply(null, row.map(function (entry) { return entry.item.h || 0; })); }, 0);
    };
    var wide = filled(items, "w", column, gap), tall = filled(items, "h", column, gap);
    var rows = tall.length < wide.length || tall.length === wide.length && height(tall) < height(wide) ? tall : wide;
    var last = rows[rows.length - 1];
    var over = last && first(last) > 0 && last.reduce(function (sum, entry) { return sum + entry.item.w + gap; }, -gap) < column * 0.6 ? rows.pop() : null;
    rows.sort(function (a, b) { return first(a) - first(b); });
    return rows.concat(over ? [over] : []).map(function (row) {
        return row.sort(function (a, b) { return a.i - b.i; }).map(function (entry) { return entry.item; });
    });
}
function filled(items, by, column, gap) {
    var left = items.map(function (item, i) { return { item: item, i: i }; });
    left.sort(function (a, b) { return (b.item[by] || 0) - (a.item[by] || 0) || a.i - b.i; });
    var rows = [];
    while (left.length) {
        var row = [], used = -gap;
        for (var n = 0; n < left.length;) {
            if (row.length && used + gap + left[n].item.w > column) {
                ++n;
                continue;
            }
            used += gap + left[n].item.w;
            row.push(left.splice(n, 1)[0]);
        }
        rows.push(row);
    }
    // Nothing is left alone at the end while the row before can spare one.
    var last = rows[rows.length - 1], before = rows[rows.length - 2];
    if (before && last.length === 1 && before.length > 2)
        last.push(before.pop());
    return rows;
}

// The same in the order given: what a search finds keeps its place while one types.
function flow(items, column, gap) {
    var rows = [], used = 0;
    items.forEach(function (item) {
        if (!rows.length || used + gap + item.w > column) {
            rows.push([]);
            used = -gap;
        }
        used += gap + item.w;
        rows[rows.length - 1].push(item);
    });
    return rows;
}

// Where the players of a row stand: the same gap between what one sees of two neighbours, all on
// one line. stills: what is empty at the edges of each picture (see Skins.still). [{x, w, h, left,
// top}]: where it starts in the row, how big what one sees is, and where that starts in the picture.
function places(items, stills, gap, ratio) {
    // Room no layer gets to doesn't count, however much (a shadow may fall on it). Inside the rest,
    // more than a shadow's width of nothing belongs to the player: a subtitle's line is longer later.
    var edge = function (empty, room) { return Math.max(room, Math.min(room + 20, empty || 0)); };
    var x = 0;
    return items.map(function (item, i) {
        var still = stills[i] || {}, left = edge(still.left, item.left), top = edge(still.top, item.top);
        var place = { x: Math.round((x - left) * ratio) / ratio + left, left: left, top: top,
                      w: item.areaW - left - edge(still.right, item.right), h: item.areaH - top - edge(still.foot, item.foot) };
        x += place.w + gap;
        return place;
    });
}

// Up and down with the arrow keys: who in the other row stands closest to this one.
function nearest(items, n, others, gap) {
    var spans = function (row) {
        var x = 0;
        return row.map(function (item) { var s = [x, x + item.w]; x += item.w + gap; return s; });
    };
    var me = spans(items)[n], middle = (me[0] + me[1]) / 2;
    var away = spans(others).map(function (s) { return Math.max(0, s[0] - middle, middle - s[1]); });
    return away.indexOf(Math.min.apply(null, away));
}

// Some image in there is still being read (2 is Image.Loading).
function loading(item) {
    if (item.status === 2 && item.source !== undefined)
        return true;
    for (var i = 0; i < item.children.length; ++i)
        if (loading(item.children[i]))
            return true;
    return false;
}

// A player that is there from its first moment: its cover and texts don't come in with a transition
// and, for a picture, the lines of its lyrics don't glide into their places either.
function atOnce(skin, picture) {
    (skin.elements || []).forEach(function (e) {
        if (!e.props)
            return;
        e.props.transition = "none";
        if (picture && e.type === "lyrics")
            e.props.scrollTime = 0;
    });
    return skin;
}
