import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.UPower

// System control: levels, radios, power profile and whatever is playing.
Scope {
    id: root

    readonly property bool open: Session.popup === "control"
    readonly property var player: {
        const players = Mpris.players.values;
        return players.find(p => p.isPlaying) ?? players[0] ?? null;
    }

    IpcHandler {
        target: "control"

        function toggle(): void {
            Session.toggle("control");
        }
    }

    PanelWindow {
        visible: root.open
        screen: Theme.focusedScreen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "retro-control"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        onVisibleChanged: {
            if (visible) {
                Sys.refreshBrightness();
                keys.forceActiveFocus();
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: Session.close()
        }

        Item {
            id: keys

            focus: true
            Keys.onEscapePressed: Session.close()
        }

        Frame {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: Theme.barHeight + 14
            anchors.rightMargin: 14
            width: 520
            height: body.implicitHeight + 2 * padding
            title: "sys.ctl"
            layer.enabled: true
            layer.effect: Glow {}

            MouseArea {
                anchors.fill: parent
            }

            Column {
                id: body

                width: parent.width
                spacing: 12

                Line {
                    label: "volume"
                    labelAlert: Audio.muted
                    onLabelClicked: Audio.toggleMute()

                    Meter {
                        anchors.verticalCenter: parent.verticalCenter
                        value: Audio.volume
                        segments: 20
                        interactive: true
                        color: Audio.muted ? Theme.dim : Theme.fg
                        onPicked: v => Audio.setVolume(v)
                    }

                    RText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Audio.muted ? "MUTE" : Theme.pad(Audio.volume * 100, 3) + "%"
                        color: Audio.muted ? Theme.alert : Theme.fg
                    }
                }

                Line {
                    label: "mic"
                    labelAlert: Audio.micMuted
                    onLabelClicked: Audio.toggleMicMute()

                    Meter {
                        anchors.verticalCenter: parent.verticalCenter
                        value: Audio.micVolume
                        segments: 20
                        interactive: true
                        color: Audio.micMuted ? Theme.dim : Theme.fg
                        onPicked: v => Audio.setMicVolume(v)
                    }

                    RText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Audio.micMuted ? "MUTE" : Theme.pad(Audio.micVolume * 100, 3) + "%"
                        color: Audio.micMuted ? Theme.alert : Theme.fg
                    }
                }

                Line {
                    label: "bright"

                    Meter {
                        anchors.verticalCenter: parent.verticalCenter
                        value: Sys.brightness
                        segments: 20
                        interactive: true
                        onPicked: v => Sys.setBrightness(v)
                    }

                    RText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Theme.pad(Sys.brightness * 100, 3) + "%"
                    }
                }

                Line {
                    label: "profile"

                    Repeater {
                        model: [
                            {
                                name: "saver",
                                value: PowerProfile.PowerSaver
                            },
                            {
                                name: "balanced",
                                value: PowerProfile.Balanced
                            },
                            {
                                name: "perf",
                                value: PowerProfile.Performance
                            }
                        ]

                        Toggle {
                            required property var modelData

                            text: modelData.name
                            on: PowerProfiles.profile === modelData.value
                            visible: modelData.value !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile
                            onClicked: PowerProfiles.profile = modelData.value
                        }
                    }
                }

                Line {
                    label: "wifi"

                    Toggle {
                        text: Sys.wifiOn ? "on" : "off"
                        on: Sys.wifiOn
                        onClicked: Sys.setWifi(!Sys.wifiOn)
                    }

                    RText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        text: Sys.netType === "wifi" ? Sys.ssid + "  " + Sys.signal + "%" : Sys.netType === "ethernet" ? "WIRED: " + Sys.ssid : "NO CARRIER"
                        elide: Text.ElideRight
                        color: Sys.netType === "" ? Theme.alert : Theme.fg
                    }

                    Toggle {
                        text: ">>"
                        onClicked: Session.openComms("net")
                    }
                }

                Line {
                    label: "bluetooth"

                    Toggle {
                        text: Sys.btOn ? "on" : "off"
                        on: Sys.btOn
                        enabled: Sys.btAdapter !== null
                        onClicked: Sys.setBluetooth(!Sys.btOn)
                    }

                    RText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        text: Sys.btAdapter === null ? "NO ADAPTER" : Sys.btLinked.map(d => d.name).join(", ")
                        elide: Text.ElideRight
                        color: Sys.btAdapter === null ? Theme.mid : Theme.fg
                    }

                    Toggle {
                        text: ">>"
                        enabled: Sys.btAdapter !== null
                        onClicked: Session.openComms("bt")
                    }
                }

                Line {
                    label: "dnd"

                    Toggle {
                        text: Session.dnd ? "on" : "off"
                        on: Session.dnd
                        onClicked: Session.dnd = !Session.dnd
                    }

                    RText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Session.dnd ? "TRANSMISSIONS HELD" : ""
                        color: Theme.mid
                    }
                }

                Rule {}

                Column {
                    width: parent.width
                    spacing: 6
                    visible: root.player !== null

                    RText {
                        text: "NOW PLAYING  //  " + (root.player?.identity ?? "")
                        caps: true
                        color: Theme.mid
                    }

                    RText {
                        width: parent.width
                        text: [root.player?.trackArtist, root.player?.trackTitle].filter(s => s).join(" - ") || "UNTITLED"
                        color: Theme.hot
                        elide: Text.ElideRight
                    }

                    Row {
                        spacing: 10

                        Toggle {
                            text: "|<<"
                            enabled: root.player?.canGoPrevious ?? false
                            onClicked: root.player.previous()
                        }

                        Toggle {
                            text: root.player?.isPlaying ? "pause" : "play"
                            on: root.player?.isPlaying ?? false
                            enabled: root.player?.canTogglePlaying ?? false
                            onClicked: root.player.togglePlaying()
                        }

                        Toggle {
                            text: ">>|"
                            enabled: root.player?.canGoNext ?? false
                            onClicked: root.player.next()
                        }
                    }
                }

                Rule {
                    visible: root.player !== null
                }

                RText {
                    width: parent.width
                    text: "UP " + Sys.formatUptime(Sys.uptime) + "   TEMP " + Sys.temp + "C   MEM " + Sys.memUsedGiB.toFixed(1) + "/" + Sys.memTotalGiB.toFixed(1) + "G"
                    color: Theme.mid
                    elide: Text.ElideRight
                }
            }
        }
    }
}
