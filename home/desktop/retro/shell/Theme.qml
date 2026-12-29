pragma Singleton

import QtQuick
import Quickshell

// Colours come from Config.qml, which Nix generates from retro/palette.nix.
Singleton {
    id: root

    readonly property color bg: Config.bg
    readonly property color panel: Config.panel
    readonly property color dim: Config.dim
    readonly property color mid: Config.mid
    readonly property color fg: Config.fg
    readonly property color hot: Config.hot
    readonly property color alert: Config.alert

    // Glass TTY VT220 is drawn on a 20px grid, so multiples of 20 stay crisp.
    readonly property string font: "Glass TTY VT220"
    readonly property int fontSize: 20

    readonly property int barHeight: 36
    readonly property int gap: 10

    // One shared cursor blink keeps every cursor on screen in phase.
    property bool blink: true

    Timer {
        interval: 530
        repeat: true
        running: true
        onTriggered: root.blink = !root.blink
    }

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    function pad(n, width) {
        let s = String(Math.round(n));
        while (s.length < width)
            s = "0" + s;
        return s;
    }

    // The output niri has focus on, so popups open where the user is looking.
    readonly property var focusedScreen: {
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === Niri.focusedOutput)
                return screens[i];
        }
        return screens.length > 0 ? screens[0] : null;
    }
}
