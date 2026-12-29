import QtQuick

// The tube while Spotify plays: the sun has set and an oscilloscope traces the
// spectrum over the horizon in its place, with the lyrics running across the
// sky above it.
Item {
    id: root

    readonly property real horizon: 0.8
    readonly property int hy: Math.round(height * horizon)
    readonly property int margin: Math.round(width * 0.06)

    function clock(s) {
        s = Math.max(0, Math.floor(s));
        return Theme.pad(Math.floor(s / 60), 2) + ":" + Theme.pad(s % 60, 2);
    }

    Landscape {
        anchors.fill: parent
        horizon: root.horizon
        scenery: false
    }

    // ---- the track ---------------------------------------------------------

    Frame {
        id: info

        x: root.margin
        y: Theme.barHeight + 40
        width: 620
        height: infoBody.implicitHeight + 2 * padding
        title: "now.playing"
        layer.enabled: true
        layer.effect: Glow {}

        Column {
            id: infoBody

            width: parent.width
            spacing: 6

            RText {
                width: parent.width
                text: Music.title
                color: Theme.hot
                font.pixelSize: 2 * Theme.fontSize
                elide: Text.ElideRight
            }

            RText {
                width: parent.width
                text: Music.artist
                caps: true
                elide: Text.ElideRight
            }

            RText {
                width: parent.width
                visible: text !== ""
                text: Music.album
                color: Theme.mid
                elide: Text.ElideRight
            }

            Item {
                width: 1
                height: 6
            }

            Row {
                spacing: 12

                // Tape-deck transport: click to play or pause.
                RText {
                    width: 90
                    text: Music.playing ? "> PLAY" : "|| PAUSE"
                    color: Music.playing ? Theme.fg : Theme.alert
                    opacity: Music.playing || Theme.blink ? 1 : 0.35

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Music.player?.togglePlaying()
                    }
                }

                RText {
                    text: root.clock(Music.position)
                    color: Theme.hot
                }

                Meter {
                    anchors.verticalCenter: parent.verticalCenter
                    value: Music.length > 0 ? Music.position / Music.length : 0
                    segments: 26
                    segmentWidth: 8
                    segmentHeight: 14
                    interactive: Music.player?.canSeek ?? false
                    onPicked: v => Music.player.position = v * Music.length
                }

                RText {
                    text: root.clock(Music.length)
                    color: Theme.mid
                }
            }
        }
    }

    // ---- the lyrics --------------------------------------------------------

    Item {
        id: lyrics

        readonly property int current: Music.lineIndex
        readonly property bool synced: Music.synced
        property int previous: -1

        anchors.horizontalCenter: parent.horizontalCenter
        y: info.y + info.height + 30
        width: Math.round(root.width * 0.72)
        height: spectrum.y - y - 40
        layer.enabled: true
        layer.effect: Glow {
            strength: 0.8
        }

        function line(i) {
            const l = Music.lines[i];
            return l === undefined ? "" : l.text || "· · ·";
        }

        // Moving on to the next line rolls everything up a row; any other
        // jump (a seek, a new song) just cuts.
        onCurrentChanged: {
            if (current === previous + 1)
                roll.restart();
            previous = current;
        }

        RText {
            id: status

            anchors.centerIn: parent
            visible: Music.lines.length === 0
            text: ({
                    search: "SEARCHING LYRICS DB",
                    missing: "NO LYRICS ON FILE",
                    instrumental: "INSTRUMENTAL",
                    offline: "NO CARRIER"
                })[Music.lyricsState] ?? ""
            color: Music.lyricsState === "offline" ? Theme.alert : Theme.mid
        }

        Cursor {
            anchors.left: status.right
            anchors.leftMargin: 8
            anchors.verticalCenter: status.verticalCenter
            visible: status.visible && Music.lyricsState === "search"
        }

        Item {
            anchors.fill: parent
            visible: Music.lines.length > 0
            transform: Translate {
                id: shift
            }

            Column {
                anchors.bottom: now.top
                anchors.bottomMargin: 14
                width: parent.width
                spacing: 10

                Lyric {
                    text: lyrics.line(lyrics.current - 2)
                    color: Theme.dim
                }
                Lyric {
                    text: lyrics.line(lyrics.current - 1)
                    color: Theme.mid
                }
            }

            RText {
                id: now

                y: Math.round((parent.height - height) / 2)
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: lyrics.line(lyrics.current)
                // Unsynced lyrics only roughly follow the song, so none of
                // them is singled out.
                color: lyrics.synced ? Theme.hot : Theme.fg
                font.pixelSize: lyrics.synced ? 2 * Theme.fontSize : Theme.fontSize
            }

            Column {
                anchors.top: now.bottom
                anchors.topMargin: 14
                width: parent.width
                spacing: 10

                Lyric {
                    text: lyrics.line(lyrics.current + 1)
                    color: Theme.mid
                }
                Lyric {
                    text: lyrics.line(lyrics.current + 2)
                    color: Theme.dim
                }
            }
        }

        NumberAnimation {
            id: roll

            target: shift
            property: "y"
            from: 36
            to: 0
            duration: 260
            easing.type: Easing.OutCubic
        }

        RText {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            visible: Music.lines.length > 0 && !lyrics.synced
            text: "UNSYNCED"
            color: Theme.dim
        }
    }

    // A line before or after the current one.
    component Lyric: RText {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
    }

    // ---- the scope ---------------------------------------------------------

    Spectrum {
        id: spectrum

        x: root.margin
        width: root.width - 2 * root.margin
        y: Math.round(root.hy - height - 12)
        height: Math.round(root.height * 0.26)
    }
}
