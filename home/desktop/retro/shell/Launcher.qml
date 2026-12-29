import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Program loader: type to filter, Enter to run. Text that matches nothing runs as a shell command.
Scope {
    id: root

    readonly property bool open: Session.popup === "launcher"
    property string query: ""

    readonly property var results: {
        const q = query.trim().toLowerCase();
        const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay);
        if (q === "")
            return apps.sort((a, b) => a.name.localeCompare(b.name));

        const scored = [];
        for (const a of apps) {
            const name = a.name.toLowerCase();
            const extra = [a.genericName, a.comment, a.id].concat(Array.from(a.keywords ?? [])).join(" ").toLowerCase();
            const score = name.startsWith(q) ? 0 : name.includes(q) ? 1 : extra.includes(q) ? 2 : -1;
            if (score >= 0)
                scored.push({
                    a,
                    score
                });
        }
        return scored.sort((x, y) => x.score - y.score || x.a.name.localeCompare(y.a.name)).map(x => x.a);
    }

    function launch(entry) {
        Session.close();
        if (entry.runInTerminal)
            Quickshell.execDetached(Config.terminal.concat(["-e"], Array.from(entry.command)));
        else
            entry.execute();
    }

    function run() {
        const entry = results[list.currentIndex];
        if (entry) {
            launch(entry);
        } else if (query.trim() !== "") {
            Session.close();
            Quickshell.execDetached(["sh", "-c", query]);
        }
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            Session.toggle("launcher");
        }
    }

    PanelWindow {
        id: win

        visible: root.open
        screen: Theme.focusedScreen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: Theme.alpha(Theme.bg, 0.55)
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "retro-launcher"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        onVisibleChanged: {
            if (visible) {
                root.query = "";
                input.text = "";
                list.currentIndex = 0;
                input.forceActiveFocus();
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: Session.close()
        }

        Frame {
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2)
            width: 860
            height: 600
            title: "program loader"
            layer.enabled: true
            layer.effect: Glow {}

            MouseArea {
                anchors.fill: parent
            }

            Column {
                id: head

                width: parent.width
                spacing: 6

                RText {
                    text: "READY."
                    color: Theme.mid
                }

                Row {
                    RText {
                        text: "LOAD \""
                    }

                    TextInput {
                        id: input

                        color: Theme.hot
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        selectionColor: Theme.fg
                        selectedTextColor: Theme.panel
                        cursorDelegate: Cursor {}
                        onTextChanged: {
                            root.query = text;
                            list.currentIndex = 0;
                        }

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                Session.close();
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.run();
                            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || (event.key === Qt.Key_J && event.modifiers & Qt.ControlModifier)) {
                                list.incrementCurrentIndex();
                            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || (event.key === Qt.Key_K && event.modifiers & Qt.ControlModifier)) {
                                list.decrementCurrentIndex();
                            } else {
                                return;
                            }
                            event.accepted = true;
                        }
                    }

                    RText {
                        text: "\",8,1"
                    }
                }

                Item {
                    width: 1
                    height: 8
                }
            }

            ListView {
                id: list

                // Whole rows only, so the last one is never cut in half.
                anchors.top: head.bottom
                height: Math.floor((foot.y - 12 - head.height) / 30) * 30
                width: parent.width
                clip: true
                model: root.results
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0

                delegate: Rectangle {
                    id: row

                    required property var modelData
                    required property int index
                    readonly property bool selected: ListView.isCurrentItem

                    width: ListView.view.width
                    height: 30
                    color: selected ? Theme.fg : "transparent"

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 10
                        spacing: 16

                        RText {
                            width: 300
                            text: (row.selected ? "> " : "  ") + row.modelData.name
                            caps: true
                            elide: Text.ElideRight
                            color: row.selected ? Theme.panel : Theme.fg
                        }

                        RText {
                            width: row.width - 340
                            text: row.modelData.genericName || row.modelData.comment || ""
                            elide: Text.ElideRight
                            color: row.selected ? Theme.panel : Theme.mid
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: list.currentIndex = row.index
                        onClicked: root.launch(row.modelData)
                    }
                }
            }

            RText {
                anchors.centerIn: list
                visible: root.results.length === 0
                text: root.query.trim() === "" ? "?NO PROGRAMS ERROR" : "?FILE NOT FOUND  --  ENTER RUNS IT IN SH"
                color: Theme.mid
            }

            Item {
                id: foot

                anchors.bottom: parent.bottom
                width: parent.width
                height: 24

                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: -8
                    width: parent.width
                    height: 1
                    color: Theme.alpha(Theme.fg, 0.4)
                }

                RText {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    text: root.results.length + " PROGRAMS FOUND"
                    color: Theme.mid
                }

                RText {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    text: "UP/DN SELECT   RETURN RUN   ESC ABORT"
                    color: Theme.mid
                }
            }
        }
    }
}
