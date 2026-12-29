import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Session menu. Anything that ends the session asks Y/N first.
Scope {
    id: root

    readonly property bool open: Session.popup === "power"
    property int current: 0
    property var pending: null

    readonly property var options: [
        {
            key: "L",
            label: "lock terminal",
            confirm: false,
            run: () => Session.lock()
        },
        {
            key: "S",
            label: "suspend",
            confirm: false,
            run: () => {
                Session.lock();
                Quickshell.execDetached(["sh", "-c", "sleep 0.5; systemctl suspend"]);
            }
        },
        {
            key: "O",
            label: "log off",
            confirm: true,
            run: () => Quickshell.execDetached(["niri", "msg", "action", "quit", "--skip-confirmation"])
        },
        {
            key: "R",
            label: "reboot",
            confirm: true,
            run: () => Quickshell.execDetached(["systemctl", "reboot"])
        },
        {
            key: "P",
            label: "power off",
            confirm: true,
            run: () => Quickshell.execDetached(["systemctl", "poweroff"])
        }
    ]

    function choose(option) {
        if (option.confirm) {
            pending = option;
        } else {
            Session.close();
            option.run();
        }
    }

    IpcHandler {
        target: "power"

        function toggle(): void {
            Session.toggle("power");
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
        color: Theme.alpha(Theme.bg, 0.7)
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "retro-power"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        onVisibleChanged: {
            if (visible) {
                root.current = 0;
                root.pending = null;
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
            Keys.onPressed: event => {
                const k = event.text.toUpperCase();
                if (root.pending) {
                    if (k === "Y" || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        const option = root.pending;
                        Session.close();
                        option.run();
                    } else if (k === "N" || event.key === Qt.Key_Escape) {
                        root.pending = null;
                    }
                } else if (event.key === Qt.Key_Escape) {
                    Session.close();
                } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || event.key === Qt.Key_J) {
                    root.current = (root.current + 1) % root.options.length;
                } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || event.key === Qt.Key_K) {
                    root.current = (root.current + root.options.length - 1) % root.options.length;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.choose(root.options[root.current]);
                } else {
                    const option = root.options.find(o => o.key === k);
                    if (option)
                        root.choose(option);
                }
                event.accepted = true;
            }
        }

        Frame {
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2)
            width: 460
            height: body.implicitHeight + 2 * padding
            title: "shutdown sequence"
            accent: root.pending ? Theme.alert : Theme.fg
            layer.enabled: true
            layer.effect: Glow {}

            MouseArea {
                anchors.fill: parent
            }

            Column {
                id: body

                width: parent.width
                spacing: 4

                Item {
                    width: 1
                    height: 6
                }

                Repeater {
                    model: root.options

                    Rectangle {
                        id: item

                        required property var modelData
                        required property int index
                        readonly property bool selected: root.current === index

                        width: parent.width
                        height: 32
                        color: selected ? Theme.fg : "transparent"

                        RText {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 12
                            text: "[" + item.modelData.key + "]  " + item.modelData.label
                            caps: true
                            color: item.selected ? Theme.panel : Theme.fg
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.current = item.index
                            onClicked: root.choose(item.modelData)
                        }
                    }
                }

                Item {
                    width: 1
                    height: 12
                }

                Row {
                    spacing: 0

                    RText {
                        text: root.pending ? "CONFIRM " + root.pending.label.toUpperCase() + "? (Y/N) " : "SELECT OPTION: "
                        color: root.pending ? Theme.alert : Theme.mid
                    }

                    Cursor {
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.pending ? Theme.alert : Theme.fg
                    }
                }
            }
        }
    }
}
