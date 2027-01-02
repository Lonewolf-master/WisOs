// What Files knows besides the open folder: places, drives, labels, saved searches.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: places

    readonly property string tool: "/usr/lib/wisos/shell-files"
    property var folders: []
    property var drives: []
    readonly property string home: folders[0]?.url ?? "file://" + Quickshell.env("HOME")
    readonly property var labels: [["Red", "#e5484d"], ["Orange", "#f08c2e"], ["Yellow", "#e2b714"], ["Green", "#3a9d5d"], ["Blue", "#2f7de1"], ["Purple", "#8b5bd6"], ["Grey", "#8a94a0"]]
    readonly property var names: ({
            Red: qsTr("Red"),
            Orange: qsTr("Orange"),
            Yellow: qsTr("Yellow"),
            Green: qsTr("Green"),
            Blue: qsTr("Blue"),
            Purple: qsTr("Purple"),
            Grey: qsTr("Grey")
        })
    readonly property var colours: [["none", ""], ["red", "#e5484d"], ["orange", "#f08c2e"], ["yellow", "#e2b714"], ["green", "#3a9d5d"], ["cyan", "#22a7b8"], ["blue", "#2f7de1"], ["violet", "#8b5bd6"], ["grey", "#8a94a0"]]
    // Searches the user kept: {name, url}. They look again each time they are opened.
    property var searches: []
    property string view: "grid"
    property bool details: false
    // The file looked at, and when the files of a folder were changed.
    property string asked: ""
    property var about: null
    property string timed: ""
    property var times: ({})
    property string trouble: ""

    signal coloured

    function refresh(): void {
        listing.running = true;
    }

    function look(url: string): void {
        asked = url;
        about = null;
        looking.begin();
    }

    function readTimes(url: string): void {
        timed = url;
        times = {};
        timing.begin();
    }

    function mount(drive: var): void {
        order(["mount", drive.device], qsTr("%1 could not be opened.").arg(drive.name));
    }

    function eject(drive: var): void {
        order(["eject", drive.device], qsTr("%1 is still in use. Close what is open on it, then try again.").arg(drive.name));
    }

    function label(url: string, name: string, on: bool): void {
        order(["tag", url, on ? "on" : "off", name], qsTr("This place cannot keep labels."));
    }

    function colour(url: string, name: string): void {
        order(["colour", url, name], qsTr("This folder cannot be changed."));
    }

    function order(words: var, sorry: string): void {
        if (doing.running)
            return;
        trouble = "";
        doing.words = words;
        doing.sorry = sorry;
        doing.command = [tool, ...words];
        doing.running = true;
    }

    function keepSearch(name: string, url: string): void {
        searches = [...searches.filter(one => one.url !== url), {
                name,
                url
            }];
        remember();
    }

    function dropSearch(url: string): void {
        searches = searches.filter(one => one.url !== url);
        remember();
    }

    function remember(): void {
        saved.setText(JSON.stringify({
            searches,
            view,
            details
        }) + "\n");
    }

    // By name below this folder. KDE's engine searches, also without an index.
    function search(words: string, folder: string): string {
        return `filenamesearch:/?search=${encodeURIComponent(words)}&url=${encodeURIComponent(folder)}&title=${encodeURIComponent(words)}`;
    }

    function open(url: string): void {
        Quickshell.execDetached(["xdg-open", url]);
    }

    function send(device: var, urls: var): void {
        const files = urls.filter(one => one.startsWith("file:///")).map(one => decodeURIComponent(one.slice(7)));
        if (files.length)
            Quickshell.execDetached([Quick.tool, "send", device.id, ...files]);
    }

    function size(bytes: real): string {
        const steps = ["B", "kB", "MB", "GB", "TB"];
        let at = 0;
        for (; bytes >= 1000 && at < 4; at++)
            bytes /= 1000;
        return `${at && bytes < 10 ? bytes.toFixed(1) : Math.round(bytes)} ${steps[at]}`;
    }

    // A name for an address, for titles and for the way above the files.
    function nameOf(url: string): string {
        const known = folders.find(one => one.url === url.replace(/\/$/, "")) ?? searches.find(one => one.url === url);
        if (known)
            return known.name;
        if (url.startsWith("trash:"))
            return qsTr("Bin");
        if (url.startsWith("recentlyused:"))
            return qsTr("Recent");
        if (url.startsWith("remote:"))
            return qsTr("Network");
        if (url.startsWith("tags:"))
            return names[url.split("/").pop()] ?? qsTr("Labels");
        if (url.startsWith("filenamesearch:"))
            return qsTr("Search: %1").arg(decodeURIComponent(url.match(/[?&]search=([^&]*)/)?.[1] ?? ""));
        return decodeURIComponent(url.replace(/\/$/, "").split("/").pop()) || qsTr("This PC");
    }

    // Each step from the top, or from a place the user knows by name.
    function way(url: string): var {
        if (!url.startsWith("file:///"))
            return [{
                    name: nameOf(url),
                    url
                }];
        const parts = url.slice(8).split("/").filter(one => one);
        const steps = [{
                name: qsTr("This PC"),
                url: "file:///"
            }];
        parts.forEach((_, i) => {
            const step = "file:///" + parts.slice(0, i + 1).join("/");
            steps.push({
                name: nameOf(step),
                url: step
            });
        });
        const from = steps.findIndex(one => one.url === home);
        return from > 0 ? steps.slice(from) : steps;
    }

    Component.onCompleted: {
        try {
            const mine = JSON.parse(saved.text());
            if (Array.isArray(mine.searches))
                searches = mine.searches.filter(one => typeof one?.name === "string" && String(one.url).startsWith("filenamesearch:"));
            if (["grid", "list", "columns", "gallery"].includes(mine.view))
                view = mine.view;
            details = mine.details === true;
        } catch (error) {
            // Nothing chosen yet.
        }
        refresh();
    }

    FileView {
        id: saved

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/wisos-files.json`
        blockLoading: true
        printErrors: false
    }

    component Answer: StdioCollector {
        property var take

        onStreamFinished: {
            try {
                take(JSON.parse(text));
            } catch (error) {
                // No answer: what is shown stays.
            }
        }
    }

    Process {
        id: listing

        command: [places.tool, "places"]
        stdout: Answer {
            take: all => {
                places.folders = all.folders;
                places.drives = all.drives;
            }
        }
    }

    Process {
        id: looking

        property string url: ""

        // While one is being read, the next waits; the answer shown is always for the last one.
        function begin(): void {
            if (running || !places.asked.startsWith("file:///"))
                return;
            url = places.asked;
            command = [places.tool, "about", url];
            running = true;
        }

        onExited: if (url !== places.asked)
            begin()
        stdout: Answer {
            take: all => {
                if (looking.url === places.asked)
                    places.about = all;
            }
        }
    }

    Process {
        id: timing

        property string url: ""

        function begin(): void {
            if (running || !places.timed.startsWith("file:///"))
                return;
            url = places.timed;
            command = [places.tool, "times", url];
            running = true;
        }

        onExited: if (url !== places.timed)
            begin()
        stdout: Answer {
            take: all => {
                if (timing.url === places.timed)
                    places.times = all;
            }
        }
    }

    Process {
        id: doing

        property var words: []
        property string sorry: ""

        onExited: code => {
            places.trouble = code === 0 ? "" : sorry;
            if (["tag", "colour"].includes(words[0])) {
                places.look(words[1]);
                places.coloured();
            } else {
                places.refresh();
            }
        }
    }

    // A stick that is put in or taken out shows here. Linux says so; nobody has to ask again and again.
    Process {
        running: true
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=block"]
        stdout: SplitParser {
            onRead: later.restart()
        }
    }

    Timer {
        id: later

        interval: 900
        onTriggered: places.refresh()
    }
}
