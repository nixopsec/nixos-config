import QtQuick

// Segmented LED bar. Set `interactive` to let clicks and scrolling pick a value.
Item {
    id: root

    property real value: 0
    property int segments: 10
    property int segmentWidth: 6
    property int segmentHeight: 14
    property color color: Theme.fg
    property bool interactive: false

    signal picked(real value)

    readonly property int lit: Math.round(Math.max(0, Math.min(1, value)) * segments)

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Row {
        id: row

        spacing: 2

        Repeater {
            model: root.segments

            Rectangle {
                required property int index

                width: root.segmentWidth
                height: root.segmentHeight
                color: index < root.lit ? root.color : Theme.alpha(Theme.dim, 0.55)
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        cursorShape: Qt.PointingHandCursor

        onClicked: mouse => root.picked(Math.max(0, Math.min(1, (mouse.x + root.segmentWidth / 2) / width)))
        onWheel: wheel => root.picked(Math.max(0, Math.min(1, root.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
