import QtQuick
import Quickshell
import Quickshell.Wayland

// The desktop is the face of the tube: a vector sunset (Landscape.qml) under
// the scanlines, or the music screen (MusicScreen.qml) while Spotify plays.
// niri puts it in the backdrop (see style.nix), so it stays still behind the
// workspaces in the overview.
PanelWindow {
    id: wallpaper

    required property var modelData

    // What the tube shows. It follows Music.active half-way through the
    // channel change below, while the picture is collapsed to a line.
    property bool music: false

    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.bg
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "retro-wallpaper"

    Component.onCompleted: music = Music.active

    Connections {
        target: Music

        function onActiveChanged() {
            channel.restart();
        }
    }

    Item {
        id: picture

        anchors.fill: parent
        transform: Scale {
            id: roll

            origin.y: picture.height / 2
        }

        Landscape {
            anchors.fill: parent
            visible: !wallpaper.music
        }

        Loader {
            anchors.fill: parent
            active: wallpaper.music
            sourceComponent: MusicScreen {}
        }
    }

    // What is left of the picture while it is collapsed: one bright line.
    Rectangle {
        id: beam

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 2
        color: Theme.hot
        opacity: 0
    }

    Scanlines {
        anchors.fill: parent
        strength: 0.35
    }

    // Changing channel on an old set: the picture folds into a line, the
    // line flares, and the new picture rolls open from it.
    SequentialAnimation {
        id: channel

        ParallelAnimation {
            NumberAnimation {
                target: roll
                property: "yScale"
                to: 0.003
                duration: 170
                easing.type: Easing.InQuad
            }
            NumberAnimation {
                target: beam
                property: "opacity"
                to: 1
                duration: 170
            }
        }
        ScriptAction {
            script: wallpaper.music = Music.active
        }
        PauseAnimation {
            duration: 90
        }
        ParallelAnimation {
            NumberAnimation {
                target: roll
                property: "yScale"
                to: 1
                duration: 320
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: beam
                property: "opacity"
                to: 0
                duration: 320
            }
        }
    }
}
