import QtQuick

// A labelled settings row; the controls go after the label.
Row {
    id: line

    property string label
    property bool labelAlert: false

    signal labelClicked

    spacing: 14
    height: 28

    RText {
        anchors.verticalCenter: parent.verticalCenter
        width: 130
        text: line.label
        caps: true
        color: line.labelAlert ? Theme.alert : Theme.mid

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: line.labelClicked()
        }
    }
}
