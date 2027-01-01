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

// Fills rows `column` wide: each takes the widest player that still fits, then the next, so rows
// end full. items: [{ w, … }], in the order that is kept inside a row.
function fill(items, column, gap) {
    var left = items.map(function (item, i) { return { item: item, i: i }; });
    left.sort(function (a, b) { return b.item.w - a.item.w || a.i - b.i; });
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
    rows.forEach(function (row) { row.sort(function (a, b) { return a.i - b.i; }); });
    // (a row with a single player, in a narrow window, comes last)
    rows.sort(function (a, b) { return (a.length === 1) - (b.length === 1) || a[0].i - b[0].i; });
    return rows.map(function (row) { return row.map(function (entry) { return entry.item; }); });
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

// Where the players of a row stand: the same gap between what one sees of two neighbours. stills:
// what is empty at the edges of each (see Skins.still). [{x, w, h}], w and h without what is empty.
function places(items, stills, gap, ratio) {
    var x = 0;
    return items.map(function (item, i) {
        var still = stills[i] || {}, left = still.left || 0;
        var place = { x: Math.round((x - left) * ratio) / ratio + left, w: item.w - left - (still.right || 0), h: item.h - (still.foot || 0) };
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
