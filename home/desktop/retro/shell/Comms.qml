import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Networking
import Quickshell.Bluetooth

// Link manager: join wifi, bring ethernet up or down, pair and connect bluetooth.
// Wifi scanning and bluetooth discovery only run while their page is on screen.
Scope {
    id: root

    readonly property bool open: Session.popup === "comms"
    readonly property bool netPage: Session.commsPage !== "bt"
    readonly property int maxRows: 10

    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property bool wifiOn: wifi !== null && Networking.wifiEnabled && Networking.wifiHardwareEnabled
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btOn: adapter !== null && adapter.enabled

    readonly property bool wifiView: open && netPage && wifiOn
    readonly property bool btView: open && !netPage && btOn

    // Rebuilt on a timer and only replaced when the order changes, so the list
    // doesn't reset under the cursor every time a signal level moves.
    property var netRows: []
    property var btRows: []
    readonly property var rows: netPage ? netRows : btRows

    property string selKey: ""
    readonly property int selIndex: Math.max(0, rows.findIndex(r => r.key === selKey))
    readonly property var sel: rows[selIndex] ?? null

    property string mode: "" // "", "password" or "forget"
    property QtObject subject: null // the network or device the prompt is about
    property bool reveal: false

    property string status: ""
    property bool statusAlert: false

    property QtObject pendingNet: null
    property bool netDialing: false
    property QtObject pendingBt: null
    property string btStep: "" // "pair" or "connect"

    onOpenChanged: {
        if (open) {
            mode = "";
            subject = null;
            status = "";
            selKey = "";
            refresh();
        }
    }
    onNetPageChanged: {
        if (mode !== "")
            endPrompt();
        selKey = "";
        refresh();
    }
    onWifiOnChanged: refresh()
    onBtOnChanged: refresh()
    onWifiViewChanged: {
        if (wifi)
            wifi.scannerEnabled = wifiView;
    }
    onBtViewChanged: {
        if (adapter && adapter.discovering !== btView)
            adapter.discovering = btView;
    }
    onSelIndexChanged: list.follow()

    IpcHandler {
        target: "comms"

        function toggle(): void {
            Session.toggle("comms");
        }

        function net(): void {
            Session.openComms("net");
        }

        function bt(): void {
            Session.openComms("bt");
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.open
        onTriggered: root.refresh()
    }

    // ---- rows ----

    function buildNet() {
        const rows = [];
        for (const d of Networking.devices.values) {
            if (d.type === DeviceType.Wired)
                rows.push({
                    key: "eth:" + d.name,
                    wired: true,
                    bt: false,
                    device: d,
                    net: d.network
                });
        }
        if (wifiOn) {
            const bars = n => Math.round(n.signalStrength * 5);
            const nets = wifi.networks.values.filter(n => n.name !== "");
            nets.sort((a, b) => b.connected - a.connected || b.known - a.known || bars(b) - bars(a) || a.name.localeCompare(b.name));
            for (const n of nets)
                rows.push({
                    key: "wifi:" + n.name,
                    wired: false,
                    bt: false,
                    device: wifi,
                    net: n
                });
        }
        return rows;
    }

    function buildBt() {
        if (!btOn)
            return [];
        // Nameless devices are mostly beacons and nobody pairs with those.
        const devs = adapter.devices.values.filter(d => d.paired || d.connected || d.deviceName !== "");
        devs.sort((a, b) => b.connected - a.connected || b.paired - a.paired || a.name.localeCompare(b.name));
        return devs.map(d => ({
                    key: "bt:" + d.address,
                    wired: false,
                    bt: true,
                    device: d,
                    net: null
                }));
    }

    function same(a, b) {
        return a.length === b.length && a.every((r, i) => r.key === b[i].key && r.device === b[i].device && r.net === b[i].net);
    }

    function refresh() {
        const n = buildNet();
        if (!same(n, netRows))
            netRows = n;
        const b = buildBt();
        if (!same(b, btRows))
            btRows = b;
    }

    // ---- row readouts ----

    function linked(r) {
        return r.bt ? r.device.connected : r.net?.connected ?? false;
    }

    function busy(r) {
        if (r.bt)
            return r.device.pairing || r.device.state === BluetoothDeviceState.Connecting || r.device.state === BluetoothDeviceState.Disconnecting;
        return r.net?.stateChanging ?? false;
    }

    function stored(r) {
        return r.bt ? r.device.paired : r.net?.known ?? false;
    }

    function glyph(r) {
        return busy(r) ? (Theme.blink ? "~" : " ") : linked(r) ? "*" : stored(r) ? "+" : " ";
    }

    function rowName(r) {
        if (r.bt)
            return r.device.name || r.device.address;
        return r.wired ? "ethernet " + r.device.name : r.net.name;
    }

    function speed(mbit) {
        return mbit >= 1000 ? mbit / 1000 + "G" : mbit + "M";
    }

    function kind(icon) {
        if (icon.startsWith("audio"))
            return "AUDIO";
        if (icon === "input-keyboard")
            return "KEYBD";
        if (icon === "input-mouse" || icon === "input-tablet")
            return "MOUSE";
        if (icon === "input-gaming")
            return "PAD";
        if (icon.startsWith("phone"))
            return "PHONE";
        if (icon === "computer")
            return "HOST";
        return "DEV";
    }

    function security(n) {
        switch (n.security) {
        case WifiSecurityType.Open:
            return "OPEN";
        case WifiSecurityType.Owe:
            return "OWE";
        case WifiSecurityType.WpaPsk:
            return "WPA";
        case WifiSecurityType.Wpa2Psk:
            return "WPA2";
        case WifiSecurityType.Sae:
            return "WPA3";
        case WifiSecurityType.WpaEap:
        case WifiSecurityType.Wpa2Eap:
        case WifiSecurityType.Wpa3SuiteB192:
            return "EAP";
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep:
            return "WEP";
        case WifiSecurityType.Leap:
            return "LEAP";
        default:
            return "????";
        }
    }

    function isPsk(n) {
        return n.security === WifiSecurityType.WpaPsk || n.security === WifiSecurityType.Wpa2Psk || n.security === WifiSecurityType.Sae;
    }

    function isOpenNet(n) {
        return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe;
    }

    function stateText(r) {
        if (r.bt) {
            const d = r.device;
            if (d.pairing)
                return "PAIRING";
            if (d.state === BluetoothDeviceState.Connecting)
                return "DIALING";
            if (d.state === BluetoothDeviceState.Disconnecting)
                return "HANGUP";
            return d.connected ? "LINKED" : d.paired ? "PAIRED" : "NEW";
        }
        if (r.wired && !r.device.hasLink)
            return "UNPLUGGED";
        if (!r.net)
            return "IDLE";
        switch (r.net.state) {
        case ConnectionState.Connected:
            return "LINKED";
        case ConnectionState.Connecting:
            return "DIALING";
        case ConnectionState.Disconnecting:
            return "HANGUP";
        default:
            return r.net.known ? "SAVED" : "";
        }
    }

    function failText(reason) {
        switch (reason) {
        case ConnectionFailReason.NoSecrets:
            return "ACCESS DENIED";
        case ConnectionFailReason.WifiAuthTimeout:
            return "AUTH TIMEOUT";
        case ConnectionFailReason.WifiNetworkLost:
            return "SIGNAL LOST";
        case ConnectionFailReason.WifiClientDisconnected:
        case ConnectionFailReason.WifiClientFailed:
            return "HANDSHAKE FAILED";
        default:
            return "CONNECTION FAILED";
        }
    }

    // ---- actions ----

    function say(text, alert) {
        status = text;
        statusAlert = alert === true;
    }

    function flip() {
        Session.commsPage = netPage ? "bt" : "net";
    }

    function move(step) {
        if (rows.length > 0)
            selKey = rows[(selIndex + step + rows.length) % rows.length].key;
    }

    function radio() {
        if (netPage)
            Networking.wifiEnabled = !Networking.wifiEnabled;
        else if (adapter)
            adapter.enabled = !adapter.enabled;
    }

    function primaryText(r) {
        if (!r || busy(r))
            return "wait";
        if (linked(r))
            return "drop";
        return r.bt && !r.device.paired ? "pair" : "link";
    }

    function activate(r) {
        if (mode !== "")
            endPrompt();
        if (!r || busy(r))
            return;
        if (r.bt)
            linkBt(r.device);
        else
            linkNet(r);
    }

    function linkNet(r) {
        const n = r.net;
        if (!n) {
            say("?NO CARRIER ON " + r.device.name.toUpperCase(), true);
        } else if (n.connected) {
            pendingNet = null;
            n.disconnect();
            say("HANGING UP " + rowName(r));
        } else if (r.wired || n.known || isOpenNet(n) || n.security === WifiSecurityType.Unknown) {
            dial(n, null);
        } else if (isPsk(n)) {
            say("KEY REQUIRED FOR " + n.name);
            ask(n);
        } else {
            // Enterprise and WEP logins need more than a passphrase.
            Session.close();
            Quickshell.execDetached(Config.terminal.concat(["-e", "nmtui", "connect"]));
        }
    }

    function dial(n, psk) {
        pendingNet = n;
        netDialing = false;
        say("DIALING " + n.name + " ...");
        if (psk === null)
            n.connect();
        else
            n.connectWithPsk(psk);
    }

    function ask(n) {
        subject = n;
        reveal = false;
        mode = "password";
        pass.text = "";
        pass.forceActiveFocus();
    }

    function submit() {
        const n = subject;
        const psk = pass.text;
        if (n && n.security !== WifiSecurityType.Sae && (psk.length < 8 || psk.length > 64)) {
            say("?PASSPHRASE MUST BE 8 TO 64 CHARACTERS", true);
            return;
        }
        endPrompt();
        if (n)
            dial(n, psk);
    }

    function endPrompt() {
        mode = "";
        subject = null;
        pass.text = "";
        keys.forceActiveFocus();
    }

    function askForget(r) {
        if (mode !== "")
            endPrompt();
        if (!r)
            return;
        if (r.wired) {
            say("?CABLES HAVE NOTHING TO FORGET", true);
        } else if (!stored(r)) {
            say("?NOTHING ON FILE FOR " + rowName(r), true);
        } else {
            subject = r.bt ? r.device : r.net;
            mode = "forget";
        }
    }

    function forget() {
        const s = subject;
        endPrompt();
        if (s) {
            s.forget();
            say("ERASED " + s.name);
        }
    }

    function linkBt(d) {
        if (d.connected) {
            pendingBt = null;
            d.disconnect();
            say("RELEASING " + d.name);
        } else if (d.paired) {
            btStep = "connect";
            pendingBt = d;
            d.connect();
            say("DIALING " + d.name + " ...");
        } else {
            // Passkey prompts, if the device wants one, come from blueman's agent.
            btStep = "pair";
            pendingBt = d;
            d.pair();
            say("PAIRING " + d.name + " ...");
        }
    }

    // ---- outcome tracking ----

    Connections {
        target: root.pendingNet

        function onConnectionFailed(reason) {
            const n = root.pendingNet;
            root.pendingNet = null;
            root.say("?" + root.failText(reason) + "  " + n.name, true);
            if (root.open && root.isPsk(n) && reason !== ConnectionFailReason.WifiNetworkLost)
                root.ask(n);
        }

        function onConnectedChanged() {
            const n = root.pendingNet;
            if (n.connected) {
                root.pendingNet = null;
                root.say("CARRIER DETECTED  " + n.name);
            }
        }

        function onStateChanged() {
            const n = root.pendingNet;
            if (n.state === ConnectionState.Connecting)
                root.netDialing = true;
            else if (n.state === ConnectionState.Disconnected && root.netDialing)
                netFail.restart();
        }
    }

    // NetworkManager only gives a reason for some failures; this catches the rest.
    Timer {
        id: netFail

        interval: 800
        onTriggered: {
            const n = root.pendingNet;
            if (n && !n.connected) {
                root.pendingNet = null;
                root.say("?CONNECTION FAILED  " + n.name, true);
            }
        }
    }

    Connections {
        target: root.pendingBt

        function onPairedChanged() {
            const d = root.pendingBt;
            if (!d.paired)
                return;
            d.trusted = true;
            root.btStep = "connect";
            root.say("PAIRED  DIALING " + d.name + " ...");
            if (!d.connected)
                d.connect();
        }

        function onPairingChanged() {
            if (!root.pendingBt.pairing)
                pairCheck.restart();
        }

        function onStateChanged() {
            const d = root.pendingBt;
            if (d.state === BluetoothDeviceState.Connected) {
                root.pendingBt = null;
                root.say("LINKED  " + d.name);
            } else if (d.state === BluetoothDeviceState.Disconnected && root.btStep === "connect") {
                root.pendingBt = null;
                root.say("?NO ANSWER FROM " + d.name, true);
            }
        }
    }

    // Pair() can return just before Paired flips, so give it a moment.
    Timer {
        id: pairCheck

        interval: 1500
        onTriggered: {
            const d = root.pendingBt;
            if (d && root.btStep === "pair" && !d.paired) {
                root.pendingBt = null;
                root.say("?PAIRING FAILED  " + d.name, true);
            }
        }
    }

    // ---- window ----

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
        WlrLayershell.namespace: "retro-comms"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        onVisibleChanged: {
            if (visible)
                keys.forceActiveFocus();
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
                const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                if (root.mode === "forget") {
                    if (k === "Y" || enter)
                        root.forget();
                    else if (k === "N" || event.key === Qt.Key_Escape)
                        root.endPrompt();
                } else if (event.key === Qt.Key_Escape) {
                    Session.close();
                } else if ([Qt.Key_Tab, Qt.Key_Backtab, Qt.Key_Left, Qt.Key_Right, Qt.Key_H, Qt.Key_L].includes(event.key)) {
                    root.flip();
                } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
                    root.move(1);
                } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
                    root.move(-1);
                } else if (enter) {
                    root.activate(root.sel);
                } else if (k === "F") {
                    root.askForget(root.sel);
                } else if (k === "R") {
                    root.radio();
                } else {
                    return;
                }
                event.accepted = true;
            }
        }

        Frame {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: Theme.barHeight + 14
            anchors.rightMargin: 14
            width: 640
            height: body.implicitHeight + 2 * padding
            title: "comms.ctl"
            accent: root.mode === "forget" ? Theme.alert : Theme.fg
            layer.enabled: true
            layer.effect: Glow {}

            MouseArea {
                anchors.fill: parent
            }

            Column {
                id: body

                width: parent.width
                spacing: 12

                Row {
                    height: 28
                    spacing: 10

                    Toggle {
                        text: "network"
                        on: root.netPage
                        onClicked: Session.commsPage = "net"
                    }

                    Toggle {
                        text: "bluetooth"
                        on: !root.netPage
                        onClicked: Session.commsPage = "bt"
                    }
                }

                Line {
                    visible: root.netPage
                    label: "wifi"
                    labelAlert: root.wifi !== null && !Networking.wifiHardwareEnabled

                    Toggle {
                        text: Networking.wifiEnabled ? "on" : "off"
                        on: Networking.wifiEnabled
                        enabled: root.wifi !== null
                        onClicked: root.radio()
                    }

                    RText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.wifi === null ? "NO ADAPTER" : !Networking.wifiHardwareEnabled ? "RF KILL" : !Networking.wifiEnabled ? "RADIO SILENT" : "SCANNING " + root.wifi.name.toUpperCase()
                        color: root.wifiOn ? Theme.mid : Theme.alert
                    }

                    Cursor {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.wifiOn
                    }
                }

                Line {
                    visible: !root.netPage
                    label: "power"
                    labelAlert: root.adapter?.state === BluetoothAdapterState.Blocked

                    Toggle {
                        text: root.btOn ? "on" : "off"
                        on: root.btOn
                        enabled: root.adapter !== null
                        onClicked: root.radio()
                    }

                    RText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.adapter === null ? "NO ADAPTER" : root.adapter.state === BluetoothAdapterState.Blocked ? "RF KILL" : root.adapter.name.toUpperCase()
                        color: root.btOn ? Theme.mid : Theme.alert
                    }
                }

                Line {
                    visible: !root.netPage
                    label: "scan"

                    Toggle {
                        text: root.adapter?.discovering ? "on" : "off"
                        on: root.adapter?.discovering ?? false
                        enabled: root.btOn
                        onClicked: root.adapter.discovering = !root.adapter.discovering
                    }

                    RText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.adapter?.discovering ?? false
                        text: "SEARCHING"
                        color: Theme.mid
                    }

                    Cursor {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.adapter?.discovering ?? false
                    }
                }

                Rule {}

                Item {
                    width: parent.width
                    height: Math.max(1, Math.min(list.count, root.maxRows)) * 30

                    ListView {
                        id: list

                        function follow() {
                            if (count > 0)
                                positionViewAtIndex(root.selIndex, ListView.Contain);
                        }

                        anchors.fill: parent
                        clip: true
                        model: root.rows
                        currentIndex: root.selIndex
                        boundsBehavior: Flickable.StopAtBounds
                        highlightMoveDuration: 0
                        onModelChanged: Qt.callLater(follow)

                        delegate: Rectangle {
                            id: row

                            required property var modelData
                            required property int index
                            readonly property bool selected: index === root.selIndex
                            readonly property color ink: selected ? Theme.panel : Theme.fg
                            readonly property color faint: selected ? Theme.panel : Theme.mid

                            width: ListView.view.width
                            height: 30
                            color: selected ? Theme.fg : "transparent"

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                x: 10
                                spacing: 12

                                RText {
                                    width: 10
                                    text: root.glyph(row.modelData)
                                    color: row.selected ? Theme.panel : Theme.hot
                                }

                                RText {
                                    width: 270
                                    text: root.rowName(row.modelData)
                                    elide: Text.ElideRight
                                    color: row.ink
                                }

                                Item {
                                    width: 70
                                    height: 20

                                    Meter {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: !row.modelData.bt && !row.modelData.wired
                                        value: row.modelData.net?.signalStrength ?? 0
                                        segments: 5
                                        segmentWidth: 8
                                        segmentHeight: 12
                                        color: row.ink
                                    }

                                    RText {
                                        visible: row.modelData.bt || row.modelData.wired
                                        text: row.modelData.bt ? root.kind(row.modelData.device.icon) : row.modelData.device.hasLink ? root.speed(row.modelData.device.linkSpeed) : "--"
                                        color: row.faint
                                    }
                                }

                                RText {
                                    width: 60
                                    text: row.modelData.bt ? (row.modelData.device.batteryAvailable ? Theme.pad(row.modelData.device.battery * 100, 3) + "%" : "") : row.modelData.wired ? "" : root.security(row.modelData.net)
                                    color: row.faint
                                }

                                RText {
                                    width: 110
                                    text: root.stateText(row.modelData)
                                    color: row.selected ? Theme.panel : root.linked(row.modelData) ? Theme.hot : Theme.mid
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.selKey = row.modelData.key
                                onClicked: {
                                    root.selKey = row.modelData.key;
                                    root.activate(row.modelData);
                                }
                            }
                        }
                    }

                    RText {
                        anchors.centerIn: parent
                        visible: list.count === 0
                        text: root.netPage ? (root.wifiOn ? "SCANNING THE ETHER ..." : "?NO LINES  --  R RAISES THE RADIO") : root.adapter === null ? "?NO BLUETOOTH ADAPTER" : root.btOn ? "SEARCHING ..." : "?POWER OFF  --  R RAISES THE RADIO"
                        color: Theme.mid
                    }
                }

                Rule {}

                Item {
                    width: parent.width
                    height: 28

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - actions.width - 14
                        visible: root.mode === "password"

                        RText {
                            id: keyLabel

                            text: "KEY FOR " + (root.subject?.name ?? "") + ": "
                            width: Math.min(implicitWidth, parent.width - 120)
                            elide: Text.ElideRight
                            color: Theme.mid
                        }

                        TextInput {
                            id: pass

                            width: parent.width - keyLabel.width
                            clip: true
                            color: Theme.hot
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            echoMode: root.reveal ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "*"
                            selectionColor: Theme.fg
                            selectedTextColor: Theme.panel
                            cursorDelegate: Cursor {}

                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Escape) {
                                    root.endPrompt();
                                    root.say("ABORTED");
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    root.submit();
                                } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                                    root.reveal = !root.reveal;
                                } else {
                                    return;
                                }
                                event.accepted = true;
                            }
                        }
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.mode === "forget"

                        RText {
                            text: "ERASE " + (root.subject?.name ?? "") + "? (Y/N) "
                            color: Theme.alert
                        }

                        Cursor {
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.alert
                        }
                    }

                    RText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - actions.width - 14
                        visible: root.mode === ""
                        text: root.status || "READY."
                        elide: Text.ElideRight
                        color: root.statusAlert ? Theme.alert : Theme.mid
                    }

                    Row {
                        id: actions

                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        visible: root.sel !== null && root.mode === ""

                        Toggle {
                            text: root.primaryText(root.sel)
                            enabled: root.sel !== null && !root.busy(root.sel)
                            onClicked: root.activate(root.sel)
                        }

                        Toggle {
                            text: "forget"
                            visible: root.sel !== null && !root.sel.wired && root.stored(root.sel)
                            onClicked: root.askForget(root.sel)
                        }
                    }
                }

                RText {
                    width: parent.width
                    text: root.mode === "password" ? "RET SEND   TAB SHOW/HIDE   ESC ABORT" : root.mode === "forget" ? "Y ERASE   N KEEP" : "RET LINK   F FORGET   R RADIO   TAB PAGE   ESC EXIT"
                    color: Theme.mid
                    elide: Text.ElideRight
                }
            }
        }
    }
}
