// Brightness and night light, for every part of the shell.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: light

    property bool there: false
    property real level: 0
    property bool nightThere: false
    property bool night: false
    property bool day: true
    property real wanted: 0
    // The light under the keys; only some laptops have it.
    property bool keysThere: false
    property real keys: 0
    readonly property string tool: "/usr/lib/wisos/shell-light"
    readonly property string text: there ? qsTr("Brightness %1 %").arg(Math.round(level * 100)) : qsTr("Brightness: not on this PC")

    // Asked when the Control Center opens and after each change, not all the time.
    function refresh(): void {
        asking.running = true;
    }

    function set(to: real): void {
        if (!there)
            return;
        wanted = Math.max(0.05, Math.min(1, to));
        level = wanted;
        if (!soon.running)
            soon.start();
    }

    function setKeys(to: real): void {
        keys = Math.max(0, Math.min(1, to));
        keysSoon.restart();
    }

    // Light by day and dark by night, when the user chose that.
    function follow(): void {
        if (Theme.chosen.auto)
            Quickshell.execDetached(["/usr/lib/wisos/shell-choices", "follow", Theme.sunUp ? "light" : "dark"]);
    }

    function toggleNight(): void {
        Quickshell.execDetached([tool, "night", night ? "off" : "on"]);
        later.restart();
    }

    Process {
        id: asking

        command: [light.tool, "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [percent, night, part, keys] = text.trim().split(" ");
                light.there = Number(percent) >= 0;
                if (light.there)
                    light.level = Number(percent) / 100;
                light.nightThere = night === "on" || night === "off";
                light.night = night === "on";
                light.day = part === "day";
                light.keysThere = Number(keys) >= 0;
                if (light.keysThere)
                    light.keys = Number(keys) / 100;
            }
        }
    }

    Timer {
        id: keysSoon

        interval: 120
        onTriggered: Quickshell.execDetached([light.tool, "keys", String(Math.round(light.keys * 100))])
    }

    // While the slider moves, not more than one command in this time.
    Timer {
        id: soon

        interval: 100
        onTriggered: {
            Quickshell.execDetached([light.tool, "brightness", String(Math.round(light.wanted * 100))]);
            later.restart();
        }
    }

    // What really happened, once KDE is done.
    Timer {
        id: later

        interval: 900
        onTriggered: light.refresh()
    }
}
