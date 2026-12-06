import QtQuick
import QtQuick.Shapes

// The spectrum as an oscilloscope draws it: a sine trace running across, low
// frequencies on the left in long waves and high ones on the right in short
// ones, each swelling with the energy in its band (Music.levels). A dashed
// envelope follows the peaks, and the louder it gets the faster the waves run.
Item {
    id: root

    // Waves across the width, and how many times shorter they are at the
    // right edge than at the left.
    property real cycles: 15
    property real chirp: 6
    // Pixels between samples along the trace.
    property int step: 4

    property real phase: 0

    readonly property real mid: Math.round(height / 2)
    readonly property real amp: height / 2 - 4

    // A band level at u (0..1 across the width): Catmull-Rom through the bands,
    // pinched to nothing at both ends so the trace lands on the zero line.
    function envelope(values, u) {
        const n = values.length;
        if (n < 2)
            return 0;
        const b = u * (n - 1);
        const i = Math.min(n - 2, Math.floor(b));
        const t = b - i;
        const p0 = values[Math.max(0, i - 1)];
        const p1 = values[i];
        const p2 = values[i + 1];
        const p3 = values[Math.min(n - 1, i + 2)];
        const v = 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t);
        const edge = Math.max(0, Math.min(1, u / 0.04, (1 - u) / 0.04));
        return Math.max(0, Math.min(1, v)) * edge * edge * (3 - 2 * edge);
    }

    function redraw() {
        const levels = Music.levels;
        const peaks = Music.peaks;
        const w = width;
        if (w <= 0)
            return;

        let energy = 0;
        for (const v of levels)
            energy += v;
        energy /= Math.max(1, levels.length);
        phase = (phase + 0.05 + 0.3 * energy) % (2 * Math.PI);

        // The phase grows exponentially across, so the waves shorten
        // steadily from left to right.
        const k = 2 * Math.PI * cycles / (chirp - 1);
        const sine = [];
        const top = [];
        const bottom = [];
        for (let x = 0; x < w + step; x += step) {
            const px = Math.min(x, w);
            const u = px / w;
            const a = amp * envelope(levels, u);
            const p = amp * envelope(peaks, u);
            const theta = k * (Math.pow(chirp, u) - 1) - phase;
            sine.push(Qt.point(px, mid - a * Math.sin(theta)));
            top.push(Qt.point(px, mid - p));
            bottom.push(Qt.point(px, mid + p));
        }
        sinePath.path = sine;
        envelopePath.paths = [top, bottom];
    }

    Connections {
        target: Music

        function onLevelsChanged() {
            root.redraw();
        }
    }

    onWidthChanged: redraw()
    onHeightChanged: redraw()

    // Zero line, with a tick every tenth of the way.
    Rectangle {
        y: root.mid
        width: parent.width
        height: 1
        color: Theme.alpha(Theme.fg, 0.25)
    }

    Repeater {
        model: 11

        Rectangle {
            required property int index

            x: Math.round(index * (root.width - 1) / 10)
            y: root.mid - 4
            width: 1
            height: 9
            color: Theme.alpha(Theme.fg, 0.35)
        }
    }

    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 4
        layer.effect: Glow {
            strength: 0.9
        }

        Shape {
            anchors.fill: parent

            ShapePath {
                strokeColor: Theme.alpha(Theme.mid, 0.7)
                strokeWidth: 1
                strokeStyle: ShapePath.DashLine
                dashPattern: [3, 4]
                fillColor: "transparent"

                PathMultiline {
                    id: envelopePath
                }
            }

            ShapePath {
                strokeColor: Theme.hot
                strokeWidth: 2
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin

                PathPolyline {
                    id: sinePath
                }
            }
        }
    }
}
