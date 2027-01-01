// What can be played and in which order, for every design. The window plays it.
pragma Singleton

import QtCore
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: box

    readonly property string tool: "/usr/lib/wisos/shell-media"
    property var all: []
    readonly property var music: all.filter(one => !one.film)
    readonly property var films: all.filter(one => one.film)
    property var queue: []
    property int place: -1
    readonly property var one: queue[place] ?? null
    property bool mixed: false
    // "none", "all" or "one".
    property string again: "none"
    readonly property bool more: queue.length > 1 && (place + 1 < queue.length || again === "all")
    property string trouble: ""
    property bool looked: false
    // Where long ones were left.
    property var marks: ({})

    // Also when the same one is asked for once more.
    signal start

    function refresh(): void {
        looking.running = true;
    }

    function play(list: var, index: int): void {
        if (!list[index])
            return;
        trouble = "";
        if (mixed) {
            const rest = list.filter((one, i) => i !== index);
            queue = [list[index], ...shuffled(rest)];
            place = 0;
        } else {
            queue = list;
            place = index;
        }
        start();
    }

    function shuffled(list: var): var {
        const out = [...list];
        for (let i = out.length - 1; i > 0; i--) {
            const j = Math.floor(Math.random() * (i + 1));
            [out[i], out[j]] = [out[j], out[i]];
        }
        return out;
    }

    function mix(): void {
        mixed = !mixed;
        if (!one)
            return;
        // The one that plays goes on; only what comes after it changes.
        const now = one;
        const known = new Set(queue.map(other => other.url));
        const inOrder = all.filter(other => known.has(other.url));
        const list = inOrder.length === queue.length ? inOrder : queue;
        queue = mixed ? [now, ...shuffled(queue.filter(other => other !== now))] : list;
        place = Math.max(0, queue.findIndex(other => other.url === now.url));
    }

    // By itself is when the last one came to its end.
    function next(byItself: bool): bool {
        if (byItself && again === "one") {
            start();
            return true;
        }
        if (place + 1 < queue.length)
            place++;
        else if (again === "all" && queue.length)
            place = 0;
        else
            return false;
        start();
        return true;
    }

    function previous(): void {
        place = place > 0 ? place - 1 : Math.max(0, again === "all" ? queue.length - 1 : 0);
        start();
    }

    function open(address: string): void {
        asking.command = [tool, "beside", address];
        asking.running = true;
    }

    function leave(url: string, at: real, length: real): void {
        const all = Object.assign({}, marks);
        delete all[url];
        // Songs start from the beginning, and so does a film that was seen to its end.
        if (length > 600000 && at > 30000 && at < length * 0.95)
            all[url] = Math.round(at);
        for (const old of Object.keys(all).slice(0, -50))
            delete all[old];
        marks = all;
        saved.setText(JSON.stringify(marks) + "\n");
    }

    Component.onCompleted: {
        try {
            marks = JSON.parse(saved.text());
        } catch (error) {
            marks = {};
        }
        refresh();
    }

    FileView {
        id: saved

        path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/wisos-player.json`
        blockLoading: true
        printErrors: false
    }

    Process {
        id: looking

        command: [box.tool, "list", ...[StandardPaths.MusicLocation, StandardPaths.MoviesLocation].map(one => String(StandardPaths.writableLocation(one)))]
        stdout: StdioCollector {
            onStreamFinished: {
                box.looked = true;
                try {
                    box.all = JSON.parse(text);
                } catch (error) {
                    box.all = [];
                }
            }
        }
    }

    Process {
        id: asking

        stdout: StdioCollector {
            id: found
        }
        onExited: code => {
            if (code !== 0) {
                box.trouble = qsTr("This file is no longer there.");
                return;
            }
            const {
                at,
                all
            } = JSON.parse(found.text);
            // After a song comes a song, not the film beside it.
            const same = all.filter(one => one.film === all[at].film);
            box.play(same, same.indexOf(all[at]));
        }
    }
}
