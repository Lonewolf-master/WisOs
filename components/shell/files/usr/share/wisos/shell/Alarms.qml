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

    function refresh(): void {
        listing.running = true;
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

    function cityName(zone: string): string {
        return zone.split("/").pop().replace(/_/g, " ");
    }

    Component.onCompleted: {
        try {
            cities = JSON.parse(saved.text()).filter(one => typeof one === "string");
        } catch (error) {
            cities = [];
        }
        refresh();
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
        id: listing

        command: [alarms.tool, "list"]
        stdout: Answer {
            take: found => {
                alarms.all = found.alarms;
                alarms.timers = found.timers;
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
