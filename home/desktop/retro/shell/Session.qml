pragma Singleton

import QtQuick
import Quickshell

// Which overlays are open. Only one popup is open at a time.
Singleton {
    id: root

    property string popup: "" // "launcher", "control", "power", "comms" or ""
    property string commsPage: "net" // "net" or "bt"
    property bool locked: false
    property bool dnd: false

    function toggle(name) {
        popup = popup === name ? "" : name;
    }

    // Opens the link manager on a page, or closes it if that page is already up.
    function openComms(page) {
        if (popup === "comms" && commsPage === page) {
            popup = "";
        } else {
            commsPage = page;
            popup = "comms";
        }
    }

    function close() {
        popup = "";
    }

    function lock() {
        popup = "";
        locked = true;
    }
}
