import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

// Session lock: a login terminal checked against PAM, by password or fingerprint.
Scope {
    id: root

    property string password: ""
    property string status: "" // "", "checking", "denied"
    property int attempts: 0
    property string finger: "" // "" (not running), "ready", "offline"
    property real fingerStarted: 0

    function submit() {
        if (password === "" || pam.active)
            return;
        status = "checking";
        pam.start();
    }

    function unlock() {
        pam.abort();
        stopFinger();
        password = "";
        status = "";
        attempts = 0;
        Session.locked = false;
    }

    function startFinger() {
        fingerRetry.stop();
        fingerStarted = Date.now();
        finger = "ready";
        fingerPam.start();
    }

    // Aborting ends the PAM subprocess, which frees the reader for sudo and the rest.
    function stopFinger() {
        fingerRetry.stop();
        fingerMiss.stop();
        fingerPam.abort();
        finger = "";
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            Session.lock();
        }
    }

    PamContext {
        id: pam

        config: "retro-lock" // password only, see nixos/fingerprint.nix
        onPamMessage: {
            if (pam.responseRequired)
                pam.respond(root.password);
        }
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.unlock();
            } else {
                root.password = "";
                root.status = "denied";
                root.attempts++;
            }
        }
    }

    // The reader, alongside the password: a PAM service with only pam_fprintd,
    // which gives up after three misses or 30s, so it's restarted for as long
    // as the screen stays locked.
    PamContext {
        id: fingerPam

        config: "retro-lock-finger"
        onPamMessage: {
            if (fingerPam.messageIsError)
                fingerMiss.restart();
        }
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.unlock();
                return;
            }
            if (!Session.locked)
                return;
            // Failing straight away (no reader, nothing enrolled, fprintd down)
            // means it can't work right now: check back later instead of spinning.
            const quick = Date.now() - root.fingerStarted < 2000;
            root.finger = quick ? "offline" : "ready";
            fingerRetry.interval = quick ? 5000 : 500;
            fingerRetry.restart();
        }
    }

    Timer {
        id: fingerRetry

        onTriggered: {
            if (Session.locked)
                root.startFinger();
        }
    }

    // Keeps NO MATCH up for a moment; pam_fprintd asks for the next touch right away.
    Timer {
        id: fingerMiss

        interval: 2000
    }

    Connections {
        target: Session

        function onLockedChanged() {
            if (Session.locked)
                root.startFinger();
            else
                root.stopFinger();
        }
    }

    WlSessionLock {
        locked: Session.locked

        WlSessionLockSurface {
            id: surface

            color: Theme.bg

            Scanlines {
                anchors.fill: parent
                strength: 0.35
            }

            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: Glow {
                    strength: 1.2
                }

                Column {
                    x: Math.round((parent.width - width) / 2)
                    y: Math.round((parent.height - height) / 2) - 40
                    spacing: 14

                    RText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(clock.date, "HH:mm")
                        font.pixelSize: 160
                        color: Theme.hot
                    }

                    RText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(clock.date, "dddd dd MMMM yyyy")
                        caps: true
                        color: Theme.mid
                    }

                    Item {
                        width: 1
                        height: 50
                    }

                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 560
                        spacing: 8

                        RText {
                            text: Sys.host.toUpperCase() + " TERMINAL SYSTEM  //  SESSION LOCKED"
                            color: Theme.mid
                        }

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Theme.alpha(Theme.fg, 0.4)
                        }

                        Item {
                            width: 1
                            height: 6
                        }

                        RText {
                            text: "LOGIN:    " + (Quickshell.env("USER") ?? "")
                        }

                        Row {
                            RText {
                                text: "PASSWORD: " + "*".repeat(root.password.length)
                            }

                            Cursor {
                                anchors.verticalCenter: parent.verticalCenter
                                active: root.status !== "checking"
                            }
                        }

                        RText {
                            visible: root.finger !== ""
                            text: "FINGER:   " + (fingerMiss.running ? "NO MATCH" : root.finger === "offline" ? "OFFLINE" : "TOUCH SENSOR")
                            color: fingerMiss.running ? Theme.alert : root.finger === "offline" ? Theme.mid : Theme.fg
                            opacity: fingerMiss.running && !Theme.blink ? 0.3 : 1
                        }

                        Item {
                            width: 1
                            height: 6
                        }

                        RText {
                            text: root.status === "checking" ? "VERIFYING ..." : root.status === "denied" ? "ACCESS DENIED  //  ATTEMPT " + root.attempts : ""
                            color: root.status === "denied" ? Theme.alert : Theme.fg
                            opacity: root.status === "denied" && !Theme.blink ? 0.3 : 1
                        }
                    }
                }

                RText {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: 40
                    text: (Sys.hasBattery ? "BAT " + Theme.pad(Sys.batteryLevel * 100, 3) + "%" + (Sys.onAc ? " AC" : "") + "   " : "") + "KB " + Niri.layout.slice(0, 2).toUpperCase()
                    color: Theme.mid
                }
            }

            // Invisible field that collects keystrokes; the stars above echo it.
            TextInput {
                id: input

                width: 0
                height: 0
                opacity: 0
                focus: true
                echoMode: TextInput.Password
                onTextEdited: {
                    root.password = text;
                    if (root.status === "denied")
                        root.status = "";
                }
                onAccepted: root.submit()
                Keys.onEscapePressed: root.password = ""
                Component.onCompleted: forceActiveFocus()
            }

            // Typing replaces the field's text, so clearing the password is pushed in explicitly.
            Connections {
                target: root

                function onPasswordChanged() {
                    if (input.text !== root.password)
                        input.text = root.password;
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: input.forceActiveFocus()
            }
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }
}
