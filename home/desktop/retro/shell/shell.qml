//@ pragma UseQApplication
//@ pragma IconTheme Papirus-Dark

import QtQuick
import Quickshell

// PHOSPHOR: an 80s CRT terminal shell for niri.
// IPC targets (qs -c retro ipc call <target> <fn>):
//   launcher toggle | control toggle | power toggle | lock lock | osd brightness
//   comms toggle | comms net | comms bt
ShellRoot {
    Variants {
        model: Quickshell.screens

        Wallpaper {}
    }

    Variants {
        model: Quickshell.screens

        Bar {}
    }

    Launcher {}
    ControlPanel {}
    Comms {}
    PowerMenu {}
    Notifications {}
    Osd {}
    LockScreen {}
}
