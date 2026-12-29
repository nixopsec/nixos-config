import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Level readout for the volume and brightness keys.
Scope {
    id: root

    property string label: ""
    property real value: 0
    property bool muted: false
    property bool shown: false
    // Pipewire reports the starting volume as a change; stay quiet until then.
    property bool armed: false

    function show(label, value, muted) {
        if (!armed)
            return;
        root.label = label;
        root.value = value;
        root.muted = muted;
        shown = true;
        hide.restart();
    }

    Timer {
        running: true
        interval: 2000
        onTriggered: root.armed = true
    }

    Timer {
        id: hide

        interval: 1400
        onTriggered: root.shown = false
    }

    Connections {
        target: Audio

        function onVolumeChanged() {
            root.show("volume", Audio.volume, Audio.muted);
        }

        function onMutedChanged() {
            root.show("volume", Audio.volume, Audio.muted);
        }
    }

    Connections {
        target: Sys

        function onBrightnessChanged() {
            root.show("bright", Sys.brightness, false);
        }
    }

    // The brightness keys run brightnessctl and then call this to refresh the readout.
    IpcHandler {
        target: "osd"

        function brightness(): void {
            Sys.refreshBrightness();
        }
    }

    PanelWindow {
        visible: root.shown
        screen: Theme.focusedScreen
        anchors.bottom: true
        margins.bottom: 90
        implicitWidth: box.width
        implicitHeight: box.height
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "retro-osd"

        Rectangle {
            id: box

            width: row.implicitWidth + 40
            height: row.implicitHeight + 24
            color: Theme.panel
            border.color: Theme.fg
            border.width: 2
            layer.enabled: true
            layer.effect: Glow {}

            Row {
                id: row

                anchors.centerIn: parent
                spacing: 16

                RText {
                    width: 90
                    text: root.label
                    caps: true
                    color: Theme.mid
                }

                Meter {
                    anchors.verticalCenter: parent.verticalCenter
                    value: root.value
                    segments: 24
                    segmentWidth: 8
                    segmentHeight: 18
                    color: root.muted ? Theme.dim : Theme.fg
                }

                RText {
                    width: 60
                    text: root.muted ? "MUTE" : Theme.pad(root.value * 100, 3) + "%"
                    color: root.muted ? Theme.alert : Theme.hot
                }
            }
        }
    }
}
