// How the desktop is arranged: desktops, hot corners, menu bar, stage and stacks. For
// every design. What is heavy (menus of programs, the stage) only works while it is on.
pragma Singleton

import QtCore
import QtQuick
import Quickshell
import Quickshell.Io
import org.kde.taskmanager as TaskManager
import "island.js" as Islands

Singleton {
    // Stillness: only the time stays, so the widgets and the files on the desktop go too.
    property bool still: false

    id: desk

    readonly property string tool: "/usr/lib/wisos/shell-desk"
    // Waterline is one line at the bottom, so there the bar on top is a choice.
    property bool bar: Theme.horizon
    property bool stage: false
    property bool tidy: false
    // Holding a key to speak: "ctrl", "alt", "shift", or another one in Qt's numbers.
    property bool speech: true
    property var speechKey: "ctrl"
    // The Island: its shape, which each design keeps for itself, and how large it is.
    property string island: "pebble"
    property real islandSize: 1
    // Waterline's own wave rises from the line below; every other one stands on top.
    readonly property bool islandOnTop: Theme.horizon || island !== "wave"
    // The tab at the right edge, and what it shows.
    property bool side: false
    property var sideShows: ["battery", "processor", "memory", "disk"]
    property var folders: [String(StandardPaths.writableLocation(StandardPaths.DownloadLocation))]
    // The folder whose files are shown now.
    property string folder: ""

    readonly property var desktops: spaces.desktopIds.map((id, index) => ({
                id,
                index,
                name: spaces.desktopNames[index] ?? String(index + 1),
                here: id === spaces.currentDesktop
            }))
    readonly property var current: spaces.currentDesktop

    property var corners: ({})
    property bool fullscreen: false
    property bool ready: false
    property var kept: ({})

    function set(what: string, to: var): void {
        desk[what] = to;
        remember();
    }

    function remember(): void {
        if (!ready)
            return;
        // Each design keeps its own answer about the bar.
        kept = Object.assign({}, kept, {
            [Theme.horizon ? "barHorizon" : "barWaterline"]: bar,
            [Theme.horizon ? "islandHorizon" : "islandWaterline"]: island,
            islandSize,
            stage,
            tidy,
            side,
            sideShows,
            speech,
            speechKey,
            folders
        });
        saved.setText(JSON.stringify(kept) + "\n");
    }

    function mine(): var {
        try {
            return JSON.parse(saved.text()) ?? {};
        } catch (error) {
            return {};
        }
    }

    function go(id: var): void {
        Quickshell.execDetached([tool, "go", String(id)]);
    }

    function add(): void {
        Quickshell.execDetached([tool, "add", String(spaces.numberOfDesktops)]);
    }

    function remove(index: int): void {
        if (spaces.numberOfDesktops > 1)
            Quickshell.execDetached([tool, "remove", String(spaces.desktopIds[index])]);
    }

    function rename(id: var, name: string): void {
        if (name.trim())
            Quickshell.execDetached([tool, "rename", String(id), name]);
    }

    function refresh(): void {
        asking.running = true;
    }

    function setCorner(corner: string, what: string): void {
        corners = Object.assign({}, corners, {
            [corner]: what
        });
        order(["corner", corner, what]);
    }

    function toggleFullscreen(): void {
        fullscreen = !fullscreen;
        order(["fullscreen", fullscreen ? "on" : "off"]);
    }

    // One after the other: each reads the settings before it writes them.
    property var waiting: []

    function order(words: var): void {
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

    function chooseFolder(): void {
        choosing.running = true;
    }

    function dropFolder(url: string): void {
        set("folders", folders.filter(one => one !== url));
    }

    function folderName(url: string): string {
        return decodeURIComponent(url.replace(/\/$/, "").split("/").pop());
    }

    Component.onCompleted: {
        const all = mine();
        kept = all;
        bar = all[Theme.horizon ? "barHorizon" : "barWaterline"] ?? Theme.horizon;
        const shape = all[Theme.horizon ? "islandHorizon" : "islandWaterline"];
        if (Islands.known(shape))
            island = shape;
        if ([0.88, 1, 1.18].includes(all.islandSize))
            islandSize = all.islandSize;
        stage = all.stage === true;
        tidy = all.tidy === true;
        side = all.side === true;
        speech = all.speech !== false;
        if (["alt", "shift"].includes(all.speechKey) || (Number.isInteger(all.speechKey) && all.speechKey > 0 && all.speechKey < 0x20000000))
            speechKey = all.speechKey;
        if (Array.isArray(all.sideShows))
            sideShows = all.sideShows.filter(one => typeof one === "string");
        if (Array.isArray(all.folders))
            folders = all.folders.filter(one => typeof one === "string" && one.startsWith("file:///"));
        ready = true;
    }

    FileView {
        id: saved

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/wisos-desk.json`
        blockLoading: true
        printErrors: false
    }

    TaskManager.VirtualDesktopInfo {
        id: spaces
    }

    Process {
        id: asking

        command: [desk.tool, "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const now = JSON.parse(text);
                    desk.corners = now.corners;
                    desk.fullscreen = now.fullscreen;
                } catch (error) {
                    // No answer: what is shown stays.
                }
            }
        }
    }

    Process {
        id: doing

        onExited: Qt.callLater(desk.waiting.length ? desk.next : desk.refresh)
    }

    Process {
        id: choosing

        command: [desk.tool, "folder"]
        stdout: StdioCollector {
            onStreamFinished: {
                const url = text.trim();
                if (url.startsWith("file:///") && !desk.folders.includes(url))
                    desk.set("folders", [...desk.folders, url]);
            }
        }
    }
}
