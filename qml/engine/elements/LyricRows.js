.pragma library

// Where the letters of a line of lyrics are, for the light that follows them: the x of each one and
// the rows the line wraps into (top, height, letters c0 to c1, from x0 to x1). `edit` is a TextEdit
// with the line in it (it can tell, a Text can't).
//
// Arabic and Hebrew are read from the right. Their rows are measured as seen in a mirror, so x always
// grows along the words, and marked `rtl`: whoever draws the light turns it over.
function measure(edit, letterWidth) {
    const n = edit.text.length, xs = [], rowOf = [], rows = [];
    for (let i = 0; n && i <= n; ++i) {
        const r = edit.positionToRectangle(i), last = rows[rows.length - 1];
        if (!last || Math.abs(r.y - last.y) > 0.5) {
            if (last)
                last.c1 = i;
            rows.push({ y: r.y, h: r.height, c0: i, c1: n, x0: r.x, x1: r.x, rtl: false });
        }
        xs.push(r.x);
        rowOf.push(rows.length - 1);
    }
    rows.forEach((row, k) => {
        const final = k === rows.length - 1, end = Math.max(row.c0, row.c1 - 1);
        // Which way the row is read. Its letters inside say: the first one of a row that starts with a
        // word of the other direction is given as if it stood at the far edge of the text.
        const first = k && row.c0 + 1 < end ? row.c0 + 1 : row.c0, there = final ? n : end - 1 > first ? end - 1 : end;
        const ltr = there === first ? !fromRight(edit.text.slice(row.c0, row.c1)) : xs[there] >= xs[first];
        if (ltr ? xs[row.c0] > xs[first] : xs[row.c0] < xs[first])
            xs[row.c0] = xs[first];
        row.x0 = row.x1 = xs[row.c0];
        const step = (from, to) => Math.max(1, ltr ? to - from : from - to);
        // A row ends after its last letter (a space there marks where the words end).
        const tail = final ? xs[n] : /\s/.test(edit.text[end]) ? xs[end]
                   : xs[end] + (ltr ? 1 : -1) * (end > row.c0 ? step(xs[end - 1], xs[end]) : letterWidth);
        for (let i = row.c0; i < row.c1; ++i) {
            row.x0 = Math.min(row.x0, tail, xs[i]);
            row.x1 = Math.max(row.x1, tail, xs[i]);
        }
        // A word of the other direction at an end of the row: nothing says where its outermost letter
        // ends, so the row is a (wide) letter longer there.
        const turnsBack = (i) => ltr ? xs[i + 1] < xs[i] : xs[i + 1] > xs[i], wide = letterWidth * 1.7, last = final ? n : end;
        if (k && turnsBack(first))
            ltr ? row.x0 -= wide : row.x1 += wide;
        if (last > first && turnsBack(last - 1))
            ltr ? row.x1 += wide : row.x0 -= wide;
        row.rtl = !ltr;
        for (let i = row.c0; i < row.c1; ++i) {
            const x = ltr ? xs[i] : row.x0 + row.x1 - xs[i];
            xs[i] = i > row.c0 ? Math.max(x, xs[i - 1]) : x; // (a word of the other kind in it: the light waits, it never goes back)
        }
        if (!final)
            row.h = rows[k + 1].y - row.y; // no gap between them: the light covers the whole line
    });
    return { xs: xs, rowOf: rowOf, rows: rows };
}

// How far the light is on a row, for a (fractional) number of letters lit.
function edge(xs, row, letters) {
    if (!row)
        return 0;
    if (letters >= row.c1)
        return row.x1;
    const at = Math.max(row.c0, letters), i = Math.floor(at);
    const a = xs[i], b = i + 1 < row.c1 ? xs[i + 1] : row.x1;
    return Math.min(row.x1, a + Math.max(0, b - a) * (at - i));
}

// Whether a line is read from the right: its first letter says (or the invisible sign for it). Notes,
// quotation marks, hearts, digits and the like say nothing.
function fromRight(text) {
    for (const c of text) {
        if (/[\u0600-\u0605\u060c\u0660-\u066c\u06dd\u06f0-\u06f9]/.test(c))
            continue;
        if (c === "\u200e")
            return false;
        if (/[\u0590-\u08ff\u200f\u202b\u2067\ufb1d-\ufdff\ufe70-\ufeff]/.test(c))
            return true;
        if (c.toLowerCase() !== c.toUpperCase() || c >= "\u0900" && !/[\u2000-\u2bff\u3000-\u303f\ufe00-\ufe0f\ud83c-\ud83e]/.test(c))
            return false;
    }
    return false;
}
