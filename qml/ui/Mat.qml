import QtQuick

// The editor grid follows the player's origin and zoom. The rulers draw their own ticks.
Canvas {
    property real originX: 0
    property real originY: 0
    property real unit: 1
    // Grid spacing in player pixels: the smallest round step that stays at least 24 px apart.
    readonly property real step: {
        for (const s of [5, 10, 20, 50, 100, 200, 500])
            if (s * unit >= 24)
                return s;
        return 1000;
    }
    readonly property var repaintKey: [width, height, originX, originY, unit]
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
        ctx.fillStyle = Theme.mat;
        ctx.fillRect(0, 0, width, height);

        const s = step * unit, major = step < 100 ? Math.round(100 / step) : 1; // a stronger line every 100 px
        ctx.lineWidth = 1;
        // minor lines, then the major ones (every 5th) on top
        const line = Theme.matLine;
        for (const pass of [0, 1]) {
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
    }
}
