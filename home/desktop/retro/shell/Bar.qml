import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.SystemTray

PanelWindow {
    id: bar

    required property var modelData

    readonly property var workspaces: {
        const own = Niri.workspacesOn(modelData.name);
        return own.length > 0 ? own : Niri.workspacesOn(Niri.focusedOutput);
    }
    readonly property var win: Niri.focusedWindow

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    color: "transparent"
    WlrLayershell.namespace: "retro-bar"

    Rectangle {
        anchors.fill: parent
        color: Theme.panel

        // Double rule along the bottom edge.
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
            width: parent.width
            height: 1
            color: Theme.alpha(Theme.fg, 0.4)
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 2
            color: Theme.fg
        }
    }

    // The font draws its own scan rows, so the raster only goes over the backgrounds.
    Scanlines {
        anchors.fill: parent
    }

    Item {
        id: content

        anchors.fill: parent
        anchors.bottomMargin: 6
        layer.enabled: true
        layer.effect: Glow {}

        Row {
            id: left

            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                    model: bar.workspaces

                    Rectangle {
                        id: ws

                        required property var modelData
                        readonly property bool occupied: modelData.active_window_id !== null

                        width: 30
                        height: 24
                        color: modelData.is_active ? Theme.fg : "transparent"
                        border.width: 1
                        border.color: modelData.is_urgent ? Theme.alert : !modelData.is_active && occupied ? Theme.alpha(Theme.fg, 0.5) : "transparent"

                        RText {
                            anchors.centerIn: parent
                            text: ws.modelData.name ?? ws.modelData.idx
                            color: ws.modelData.is_active ? Theme.panel : ws.occupied ? Theme.fg : Theme.dim
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Niri.action("focus-workspace", String(ws.modelData.idx))
                        }
                    }
                }
            }

            Row {
                id: titleRow

                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                RText {
                    text: bar.win ? (bar.win.app_id || "?").split(".").pop() : "ready."
                    caps: true
                    color: Theme.mid
                }

                RText {
                    id: title

                    readonly property real room: right.x - titleRow.x - x - 60

                    visible: bar.win !== null
                    text: bar.win?.title ?? ""
                    width: Math.max(0, Math.min(implicitWidth, room))
                    elide: Text.ElideRight
                    // Emoji in titles get burned into the phosphor too.
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: Theme.fg
                    }
                }

                Cursor {
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // Scrolling anywhere on the bar walks through workspaces.
        MouseArea {
            anchors.fill: parent
            z: -1
            onWheel: wheel => Niri.action(wheel.angleDelta.y > 0 ? "focus-workspace-up" : "focus-workspace-down")
        }

        Row {
            id: right

            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 22

            Stat {
                label: "kb"
                value: Niri.layout.slice(0, 2).toUpperCase()
                onClicked: Niri.action("switch-layout", "next")
            }

            Stat {
                label: "cpu"
                value: Theme.pad(Sys.cpu * 100, 3) + "%"
                meter: Sys.cpu
                alert: Sys.cpu > 0.9
                onClicked: Session.toggle("control")
            }

            Stat {
                label: "mem"
                value: Theme.pad(Sys.mem * 100, 3) + "%"
                meter: Sys.mem
                alert: Sys.mem > 0.9
                onClicked: Session.toggle("control")
            }

            Stat {
                label: "vol"
                value: Audio.muted ? "MUTE" : Theme.pad(Audio.volume * 100, 3) + "%"
                alert: Audio.muted
                onClicked: Session.toggle("control")
                onScrolled: up => Audio.setVolume(Audio.volume + (up ? 0.05 : -0.05))
            }

            Stat {
                label: Sys.netType === "ethernet" ? "eth" : "net"
                value: Sys.netType === "wifi" ? Theme.pad(Sys.signal, 3) + "%" : Sys.netType === "ethernet" ? "LINK" : "DOWN"
                alert: Sys.netType === ""
                onClicked: Session.openComms("net")
            }

            Stat {
                visible: Sys.btAdapter !== null
                label: "bt"
                value: !Sys.btOn ? "OFF" : Sys.btLinked.length > 0 ? "LINK" : "ON"
                onClicked: Session.openComms("bt")
            }

            Stat {
                visible: Sys.hasBattery
                label: Sys.charging ? "chg" : Sys.onAc ? "ac" : "bat"
                value: Theme.pad(Sys.batteryLevel * 100, 3) + "%"
                alert: !Sys.onAc && Sys.batteryLevel < 0.15
                onClicked: Session.toggle("control")
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                visible: SystemTray.items.values.length > 0

                Repeater {
                    model: SystemTray.items

                    Item {
                        id: trayItem

                        required property var modelData

                        width: 20
                        height: 20

                        // Tray icons are drawn in phosphor, like everything else on the tube.
                        IconImage {
                            anchors.fill: parent
                            source: trayItem.modelData.icon
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1.0
                                colorizationColor: Theme.fg
                                brightness: 0.25
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                const item = trayItem.modelData;
                                if (mouse.button === Qt.MiddleButton) {
                                    item.secondaryActivate();
                                } else if (mouse.button === Qt.RightButton || item.onlyMenu) {
                                    if (item.hasMenu) {
                                        const p = trayItem.mapToItem(null, 0, trayItem.height + 10);
                                        item.display(bar, p.x, p.y);
                                    }
                                } else {
                                    item.activate();
                                }
                            }
                        }
                    }
                }
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                RText {
                    text: Qt.formatDateTime(clock.date, "ddd dd MMM")
                    caps: true
                    color: Theme.mid
                }

                Row {
                    RText {
                        text: Qt.formatDateTime(clock.date, "HH")
                        color: Theme.hot
                    }

                    RText {
                        text: ":"
                        color: Theme.hot
                        opacity: Theme.blink ? 1 : 0.15
                    }

                    RText {
                        text: Qt.formatDateTime(clock.date, "mm")
                        color: Theme.hot
                    }
                }
            }
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    component Stat: Item {
        id: stat

        property string label
        property string value
        property real meter: -1
        property bool alert: false

        signal clicked
        signal scrolled(bool up)

        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: statRow.implicitWidth
        implicitHeight: statRow.implicitHeight

        Row {
            id: statRow

            spacing: 8

            RText {
                text: stat.label
                caps: true
                color: stat.alert ? Theme.alert : Theme.mid
            }

            Meter {
                visible: stat.meter >= 0
                anchors.verticalCenter: parent.verticalCenter
                value: stat.meter
                segments: 8
                segmentWidth: 5
                segmentHeight: 12
                color: stat.alert ? Theme.alert : Theme.fg
            }

            RText {
                text: stat.value
                color: stat.alert ? Theme.alert : Theme.fg
                opacity: stat.alert && !Theme.blink ? 0.4 : 1
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: stat.clicked()
            onWheel: wheel => stat.scrolled(wheel.angleDelta.y > 0)
        }
    }
}
