// What does not change while WisOs runs.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    readonly property string release: version.text().trim().replace(/-dev\+.*$/, qsTr(" (trial)")) || "WisOs"
    readonly property string processor: cpu.text().match(/model name\s*:\s*(.+)/)?.[1] ?? ""

    FileView {
        id: version

        path: "/etc/wisos-release"
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: cpu

        path: "/proc/cpuinfo"
        blockLoading: true
        printErrors: false
    }
}
