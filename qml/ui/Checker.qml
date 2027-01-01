import QtQuick

// The small checkerboard behind a see-through color.
Canvas {
    property real radius: 0
    property int cell: 6
    onRadiusChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        ctx.beginPath();
        ctx.roundedRect(0, 0, width, height, radius, radius);
        ctx.clip();
        for (let y = 0; y < height; y += cell)
            for (let x = 0; x < width; x += cell) {
                ctx.fillStyle = (x + y) / cell % 2 ? "#8c8d88" : "#e4e2db";
                ctx.fillRect(x, y, cell, cell);
            }
    }
}
