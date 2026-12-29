import QtQuick

// CRT raster: a dark line every `pitch` pixels. Painted once per resize.
Canvas {
    property real strength: 0.3
    property int pitch: 3

    enabled: false

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        ctx.fillStyle = Qt.rgba(0, 0, 0, strength);
        for (let y = 0; y < height; y += pitch)
            ctx.fillRect(0, y, width, 1);
    }

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
}
