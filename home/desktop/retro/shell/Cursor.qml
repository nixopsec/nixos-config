import QtQuick

// Blinking block cursor.
Rectangle {
    property bool active: true

    implicitWidth: Math.round(Theme.fontSize * 0.5)
    implicitHeight: Math.round(Theme.fontSize * 0.9)
    color: Theme.fg
    opacity: active && Theme.blink ? 1 : 0
}
