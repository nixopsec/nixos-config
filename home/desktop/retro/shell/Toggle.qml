import QtQuick

// Reverse-video push button: lit when `on`.
Rectangle {
    id: toggle

    property string text
    property bool on: false

    signal clicked

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    width: label.implicitWidth + 20
    height: 26
    color: on ? Theme.fg : "transparent"
    border.width: 1
    border.color: enabled ? Theme.fg : Theme.dim
    opacity: enabled ? 1 : 0.5

    RText {
        id: label

        anchors.centerIn: parent
        text: toggle.text
        caps: true
        color: toggle.on ? Theme.panel : Theme.fg
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: toggle.clicked()
    }
}
