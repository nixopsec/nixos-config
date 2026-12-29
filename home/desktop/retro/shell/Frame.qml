import QtQuick

// A DOS-style window: double rule border with the title sitting on the top edge.
Rectangle {
    id: root

    property string title: ""
    property color accent: Theme.fg
    property int padding: 22
    default property alias content: body.data

    color: Theme.panel
    border.color: accent
    border.width: 2

    Rectangle {
        anchors.fill: parent
        anchors.margins: 5
        color: "transparent"
        border.color: Theme.alpha(root.accent, 0.45)
        border.width: 1
    }

    Rectangle {
        visible: root.title !== ""
        x: 22
        anchors.verticalCenter: parent.top
        width: label.implicitWidth + 16
        height: label.implicitHeight
        color: root.color

        RText {
            id: label

            anchors.centerIn: parent
            text: "[ " + root.title + " ]"
            caps: true
            color: root.accent
        }
    }

    Item {
        id: body

        anchors.fill: parent
        anchors.margins: root.padding
    }
}
