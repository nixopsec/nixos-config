pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.UPower

// Machine vitals: CPU, memory, temperature, battery, network, brightness.
Singleton {
    id: root

    property real cpu: 0
    property real mem: 0
    property real memUsedGiB: 0
    property real memTotalGiB: 0
    property int temp: 0
    property real uptime: 0
    property string kernel: ""
    property string host: ""
    property string cpuModel: ""

    property string ssid: ""
    property int signal: 0
    property bool wifiOn: true
    property string netType: "" // "wifi", "ethernet" or ""

    property real brightness: 0

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery !== null && battery.ready && battery.isLaptopBattery
    readonly property real batteryLevel: hasBattery ? battery.percentage : 0
    readonly property bool charging: hasBattery && battery.state === UPowerDeviceState.Charging
    readonly property bool onAc: hasBattery && (charging || battery.state === UPowerDeviceState.FullyCharged || battery.state === UPowerDeviceState.PendingCharge)

    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btOn: btAdapter !== null && btAdapter.enabled
    readonly property var btLinked: btOn ? btAdapter.devices.values.filter(d => d.connected) : []

    property var _cpuLast: null

    function setBrightness(v) {
        const pct = Math.round(Math.max(0.01, Math.min(1, v)) * 100);
        brightness = pct / 100;
        Quickshell.execDetached(["brightnessctl", "-q", "set", pct + "%"]);
    }

    function refreshBrightness() {
        brightnessProc.running = true;
    }

    function setWifi(on) {
        wifiOn = on;
        Quickshell.execDetached(["nmcli", "radio", "wifi", on ? "on" : "off"]);
    }

    function setBluetooth(on) {
        if (btAdapter)
            btAdapter.enabled = on;
    }

    function formatUptime(s) {
        const d = Math.floor(s / 86400);
        const h = Math.floor(s % 86400 / 3600);
        const m = Math.floor(s % 3600 / 60);
        return (d > 0 ? d + "D " : "") + Theme.pad(h, 2) + ":" + Theme.pad(m, 2);
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            stat.reload();
            meminfo.reload();
            uptimeFile.reload();
            wireless.reload();
            if (tempFile.path !== "")
                tempFile.reload();
        }
    }

    FileView {
        id: stat

        path: "/proc/stat"
        onLoaded: {
            const f = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + f[4];
            const total = f.reduce((a, b) => a + b, 0);
            if (root._cpuLast) {
                const dt = total - root._cpuLast.total;
                if (dt > 0)
                    root.cpu = 1 - (idle - root._cpuLast.idle) / dt;
            }
            root._cpuLast = {
                idle,
                total
            };
        }
    }

    FileView {
        id: meminfo

        path: "/proc/meminfo"
        onLoaded: {
            const t = text();
            const total = Number(t.match(/MemTotal:\s+(\d+)/)?.[1] ?? 0);
            const avail = Number(t.match(/MemAvailable:\s+(\d+)/)?.[1] ?? 0);
            if (total > 0) {
                root.mem = 1 - avail / total;
                root.memTotalGiB = total / 1048576;
                root.memUsedGiB = (total - avail) / 1048576;
            }
        }
    }

    FileView {
        id: uptimeFile

        path: "/proc/uptime"
        onLoaded: root.uptime = Number(text().split(" ")[0])
    }

    // Link quality of the wireless interface, out of 70.
    FileView {
        id: wireless

        path: "/proc/net/wireless"
        onLoaded: {
            const line = text().split("\n")[2];
            const q = line ? Number(line.trim().split(/\s+/)[2]) : 0;
            root.signal = Math.max(0, Math.min(100, Math.round(q / 70 * 100)));
        }
    }

    FileView {
        id: tempFile

        path: ""
        onLoaded: root.temp = Math.round(Number(text()) / 1000)
    }

    FileView {
        path: "/proc/sys/kernel/osrelease"
        onLoaded: root.kernel = text().trim()
    }

    FileView {
        path: "/proc/cpuinfo"
        onLoaded: root.cpuModel = (text().match(/model name\s*:\s*(.*)/)?.[1] ?? "").replace(/\s+/g, " ").trim()
    }

    FileView {
        path: "/proc/sys/kernel/hostname"
        onLoaded: root.host = text().trim()
    }

    // The CPU package sensor; falls back to the first thermal zone.
    Process {
        running: true
        command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do [ \"$(cat $h/name)\" = coretemp ] && echo $h/temp1_input && exit; done; echo /sys/class/thermal/thermal_zone0/temp"]
        stdout: StdioCollector {
            onStreamFinished: tempFile.path = text.trim()
        }
    }

    Process {
        id: brightnessProc

        running: true
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const pct = text.split(",")[3];
                if (pct)
                    root.brightness = parseInt(pct) / 100;
            }
        }
    }

    // Active connection and radio state. Re-read whenever NetworkManager reports a change.
    Process {
        id: netProc

        running: true
        command: ["sh", "-c", "nmcli -t -f TYPE,NAME connection show --active; echo \"radio:$(nmcli radio wifi)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                let ssid = "";
                let type = "";
                for (const line of text.split("\n")) {
                    if (line.startsWith("radio:")) {
                        root.wifiOn = line.slice(6) === "enabled";
                    } else if (line.startsWith("802-11-wireless:") && type === "") {
                        type = "wifi";
                        ssid = line.slice(16);
                    } else if (line.startsWith("802-3-ethernet:")) {
                        type = "ethernet";
                        ssid = line.slice(15);
                    }
                }
                root.ssid = ssid;
                root.netType = type;
            }
        }
    }

    Process {
        id: nmMonitor

        running: true
        command: ["nmcli", "monitor"]
        stdout: SplitParser {
            onRead: netDebounce.restart()
        }
        onExited: nmRestart.start()
    }

    Timer {
        id: nmRestart

        interval: 5000
        onTriggered: nmMonitor.running = true
    }

    Timer {
        id: netDebounce

        interval: 400
        onTriggered: netProc.running = true
    }
}
