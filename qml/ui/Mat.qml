import QtQuick

// The mat a player sits on (gallery tiles, editor stage): near black, with a faint grid measured
// in the player's own pixels, counted from the player's top-left corner (`grid: false` leaves it
// plain). `originX/Y` is where that corner is (in this item), `unit` how many screen pixels one
// player pixel takes. `ticks` adds ruler marks along the top and left edges (every 10 px, longer
// every 50 and 100).
Canvas {
    id: mat
    property real originX: 0
    property real originY: 0
    property real unit: 1
    property real radius: 0
    property bool ticks: false
    property bool grid: true
    property color color: Theme.mat
    // Grid spacing in player pixels: the smallest round step that stays at least 24 px apart.
    readonly property real step: {
        for (const s of [5, 10, 20, 50, 100, 200, 500])
            if (s * unit >= 24)
                return s;
        return 1000;
    }
    readonly property var repaintKey: [width, height, originX, originY, unit, radius, ticks, grid, color]
    onRepaintKeyChanged: requestPaint()
    renderStrategy: Canvas.Immediate

    function lines(ctx, from, to, origin, stepPx, draw) {
        if (stepPx <= 0)
            return;
        let i = Math.ceil((from - origin) / stepPx);
        for (let p = origin + i * stepPx; p <= to; p += stepPx, ++i)
            draw(Math.round(p) + 0.5, i);
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        ctx.save();
        ctx.beginPath();
        if (radius > 0)
            ctx.roundedRect(0, 0, width, height, radius, radius);
        else
            ctx.rect(0, 0, width, height);
        ctx.clip();
        ctx.fillStyle = color;
        ctx.fillRect(0, 0, width, height);

        const s = step * unit, major = step < 100 ? Math.round(100 / step) : 1; // a stronger line every 100 px
        ctx.lineWidth = 1;
        // minor lines, then the major ones (every 5th) on top
        const line = Theme.matLine;
        for (const pass of grid ? [0, 1] : []) {
            ctx.strokeStyle = Qt.rgba(line.r, line.g, line.b, pass === 0 ? 0.45 : 1);
            ctx.beginPath();
            lines(ctx, 0, width, originX, s, (x, i) => {
                if ((i % major === 0) === (pass === 1)) { ctx.moveTo(x, 0); ctx.lineTo(x, height); }
            });
            lines(ctx, 0, height, originY, s, (y, i) => {
                if ((i % major === 0) === (pass === 1)) { ctx.moveTo(0, y); ctx.lineTo(width, y); }
            });
            ctx.stroke();
        }

        if (ticks) {
            const t = 10 * unit; // a mark every 10 player pixels
            ctx.strokeStyle = Theme.matTick;
            ctx.beginPath();
            lines(ctx, 0, width, originX, t, (x, i) => {
                const len = i % 10 === 0 ? 9 : i % 5 === 0 ? 6 : 3;
                ctx.moveTo(x, 0); ctx.lineTo(x, len);
            });
            lines(ctx, 0, height, originY, t, (y, i) => {
                const len = i % 10 === 0 ? 9 : i % 5 === 0 ? 6 : 3;
                ctx.moveTo(0, y); ctx.lineTo(len, y);
            });
            ctx.stroke();
        }
        ctx.restore();
    }
}
