import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications

// Notification daemon. Popups print themselves out like a teletype.
Scope {
    id: root

    property var popups: []

    function remove(n) {
        popups = popups.filter(p => p !== n);
    }

    NotificationServer {
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: false
        keepOnReload: false

        onNotification: n => {
            n.tracked = true;
            n.closed.connect(() => root.remove(n));
            if (Session.dnd && n.urgency !== NotificationUrgency.Critical) {
                n.expire();
                return;
            }
            root.popups = [n].concat(root.popups).slice(0, 5);
        }
    }

    PanelWindow {
        visible: root.popups.length > 0
        screen: Theme.focusedScreen
        anchors {
            top: true
            right: true
        }
        margins {
            top: 14
            right: 14
        }
        implicitWidth: 440
        implicitHeight: Math.max(1, stack.implicitHeight + 16)
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "retro-notifications"

        Column {
            id: stack

            y: 12
            width: parent.width
            spacing: 22
            layer.enabled: true
            layer.effect: Glow {}

            Repeater {
                model: root.popups

                Frame {
                    id: popup

                    required property var modelData
                    readonly property bool critical: modelData.urgency === NotificationUrgency.Critical
                    readonly property string message: [modelData.summary, modelData.body].filter(s => s).join("\n")
                    property int typed: 0

                    width: stack.width
                    height: content.implicitHeight + 2 * padding
                    padding: 18
                    title: modelData.appName || "transmission"
                    accent: critical ? Theme.alert : Theme.fg
                    border.width: critical && !Theme.blink ? 1 : 2

                    Column {
                        id: content

                        width: parent.width
                        spacing: 8

                        RText {
                            width: parent.width
                            text: popup.message.slice(0, popup.typed)
                            color: popup.critical ? Theme.alert : Theme.fg
                            wrapMode: Text.Wrap
                            maximumLineCount: 6
                            elide: Text.ElideRight
                        }

                        Row {
                            spacing: 10
                            visible: popup.modelData.actions.length > 0

                            Repeater {
                                model: popup.modelData.actions

                                Rectangle {
                                    id: action

                                    required property var modelData

                                    width: actionLabel.implicitWidth + 20
                                    height: 26
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Theme.fg

                                    RText {
                                        id: actionLabel

                                        anchors.centerIn: parent
                                        text: action.modelData.text
                                        caps: true
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: action.modelData.invoke()
                                    }
                                }
                            }
                        }
                    }

                    // Clicking the body dismisses; actions sit above this and take their own clicks.
                    MouseArea {
                        anchors.fill: parent
                        z: -1
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: popup.modelData.dismiss()
                    }

                    Timer {
                        interval: 12
                        repeat: true
                        running: popup.typed < popup.message.length
                        onTriggered: popup.typed = Math.min(popup.message.length, popup.typed + 2)
                    }

                    // Critical ones stay until clicked.
                    Timer {
                        interval: 6000
                        running: !popup.critical
                        onTriggered: popup.modelData.expire()
                    }
                }
            }
        }
    }
}
