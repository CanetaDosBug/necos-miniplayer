import QtQuick

// The editor's rulers, along the top and the left of the stage: the player's own pixels, 0 at its
// top-left corner, numbered every 50/100/… px depending on the zoom (tabular figures).
Item {
    id: ruler
    property bool vertical: false
    property real origin: 0  // where the player's 0 is, along the ruler (in this item)
    property real unit: 1    // screen pixels per player pixel
    property real length: vertical ? height : width
    property real extent: 0  // the player's size along this ruler: that span is marked
    // Numbers at least 56 px apart, on round values.
    readonly property real labelStep: {
        for (const s of [10, 20, 25, 50, 100, 200, 250, 500, 1000])
            if (s * unit >= 56)
                return s;
        return 2000;
    }
    readonly property real tickStep: labelStep / (labelStep % 25 === 0 && labelStep % 50 !== 0 ? 5 : labelStep >= 100 && labelStep * unit / 10 < 5 ? 5 : 10)

    Rectangle { anchors.fill: parent; color: Theme.ruler }
    Rectangle { // the span the player covers
        color: Theme.rulerSpan
        x: ruler.vertical ? 0 : Math.round(ruler.origin)
        y: ruler.vertical ? Math.round(ruler.origin) : 0
        width: ruler.vertical ? parent.width : Math.round(ruler.extent * ruler.unit)
        height: ruler.vertical ? Math.round(ruler.extent * ruler.unit) : parent.height
    }

    Canvas {
        id: marks
        anchors.fill: parent
        readonly property var repaintKey: [width, height, ruler.origin, ruler.unit, ruler.tickStep]
        onRepaintKeyChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const span = ruler.vertical ? height : width, depth = ruler.vertical ? width : height;
            const t = ruler.tickStep * ruler.unit;
            if (t <= 0)
                return;
            ctx.strokeStyle = Theme.matTick;
            ctx.lineWidth = 1;
            ctx.beginPath();
            let i = Math.ceil(-ruler.origin / t);
            const perLabel = Math.round(ruler.labelStep / ruler.tickStep);
            for (let p = ruler.origin + i * t; p <= span; p += t, ++i) {
                const q = Math.round(p) + 0.5;
                const len = i % perLabel === 0 ? depth : (perLabel % 2 === 0 && i % (perLabel / 2) === 0) ? depth * 0.45 : depth * 0.25;
                if (ruler.vertical) { ctx.moveTo(depth - len, q); ctx.lineTo(depth, q); }
                else { ctx.moveTo(q, depth - len); ctx.lineTo(q, depth); }
            }
            ctx.stroke();
            ctx.fillStyle = Theme.matLine;
            if (ruler.vertical)
                ctx.fillRect(depth - 1, 0, 1, span);
            else
                ctx.fillRect(0, depth - 1, span, 1);
        }
    }

    // The numbers (a handful, real text: tabular figures, sharp at any zoom).
    Repeater {
        model: {
            const out = [];
            const step = ruler.labelStep * ruler.unit;
            if (step <= 0)
                return out;
            for (let i = Math.ceil(-ruler.origin / step); ruler.origin + i * step <= ruler.length; ++i)
                out.push(i * ruler.labelStep);
            return out;
        }
        delegate: Text {
            required property real modelData
            readonly property real at: ruler.origin + modelData * ruler.unit
            text: Math.round(modelData)
            color: Theme.matInk
            font.family: Theme.font
            font.pixelSize: Theme.small
            font.features: { "tnum": 1 }
            // Down the side ruler the numbers turn to read upward, like on a real ruler: "-100"
            // fits, and each one sits just past its mark, as along the top.
            x: ruler.vertical ? 1 : Math.round(at) + 3
            y: ruler.vertical ? Math.round(at) + 3 + implicitWidth : 1
            rotation: ruler.vertical ? -90 : 0
            transformOrigin: Item.TopLeft
        }
    }
}
