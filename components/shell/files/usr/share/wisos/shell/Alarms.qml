// Alarms, timers and the time elsewhere. They ring also when no window is open.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: alarms

    readonly property string tool: "/usr/lib/wisos/shell-alarm"
    property var all: []
    property var timers: []
    property var cities: []
    property var offsets: ({})
    property var zones: []
    property string trouble: ""
    property var waiting: []
    // Moves only while a timer runs.
    property real now: Date.now()
    readonly property var first: timers.reduce((a, b) => !a || b.end < a.end ? b : a, null)
    readonly property string soon: first ? `${length(first.end - now / 1000)} ${first.name}`.trim() : ""

    function length(seconds: real): string {
        const two = number => String(number).padStart(2, "0");
        const all = Math.max(0, Math.ceil(seconds));
        return (all >= 3600 ? `${Math.floor(all / 3600)}:` : "") + `${two(Math.floor(all / 60) % 60)}:${two(all % 60)}`;
    }

    function refresh(): void {
        file.reload();
    }

    function take(text: string): void {
        now = Date.now();
        try {
            const found = JSON.parse(text);
            all = found.alarms;
            // One that ended while the PC was off.
            timers = found.timers.filter(one => one.end * 1000 > now - 5000);
        } catch (error) {
            all = [];
            timers = [];
        }
    }

    Timer {
        interval: 1000
        running: alarms.timers.length > 0
        repeat: true
        onTriggered: {
            alarms.now = Date.now();
            if (alarms.first.end * 1000 < alarms.now - 5000)
                alarms.refresh();
        }
    }

    // Changed by the clock, by the Island, or by a timer that rings.
    FileView {
        id: file

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/wisos-alarms.json`
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: alarms.take(text())
    }

    function order(...words): void {
        waiting = [...waiting, words];
        next();
    }

    function next(): void {
        if (doing.running || !waiting.length)
            return;
        doing.command = [tool, ...waiting[0]];
        waiting = waiting.slice(1);
        doing.running = true;
    }

    function setCities(names: var): void {
        cities = names;
        saved.setText(JSON.stringify(names) + "\n");
        askCities();
    }

    function askCities(): void {
        if (!cities.length || asking.running)
            return;
        asking.command = [tool, "zones", ...cities];
        asking.running = true;
    }

    function findZones(words: string): var {
        if (!zones.length)
            naming.running = true;
        const asked = words.toLowerCase().trim().replace(/ /g, "_");
        return asked.length < 2 ? [] : zones.filter(one => one.toLowerCase().split("/").some(part => part.startsWith(asked))).slice(0, 6);
    }

    function readZones(): void {
        if (!zones.length)
            naming.running = true;
    }

    function cityName(zone: string): string {
        return zone.split("/").pop().replace(/_/g, " ");
    }

    Component.onCompleted: {
        try {
            cities = JSON.parse(saved.text()).filter(one => typeof one === "string");
        } catch (error) {
            cities = [];
        }
        take(file.text());
        askCities();
    }

    FileView {
        id: saved

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/wisos-cities.json`
        blockLoading: true
        printErrors: false
    }

    component Answer: StdioCollector {
        property var take

        onStreamFinished: {
            try {
                take(JSON.parse(text));
            } catch (error) {
                // What is shown stays.
            }
        }
    }

    Process {
        id: asking

        stdout: Answer {
            take: found => alarms.offsets = found
        }
    }

    Process {
        id: naming

        command: [alarms.tool, "zones"]
        stdout: Answer {
            take: found => alarms.zones = found
        }
    }

    Process {
        id: doing

        onExited: code => {
            alarms.trouble = code === 0 ? "" : qsTr("This did not work.");
            alarms.refresh();
            alarms.next();
        }
    }
}
