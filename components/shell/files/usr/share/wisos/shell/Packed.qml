// A packed file: what is inside, and taking it out. For every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: packed

    readonly property string tool: "/usr/lib/wisos/shell-pack"
    property string file: ""
    readonly property string name: file.replace(/^.*\//, "")
    readonly property string folder: file.replace(/\/[^/]*$/, "") || "/"
    property var items: []
    property int count: 0
    property real bytes: 0
    property bool cut: false
    // The folder inside that is shown, "" is the top.
    property string inside: ""
    property string trouble: ""
    property string made: ""
    property bool locked: false
    readonly property bool reading: listing.running
    readonly property bool busy: taking.running
    property var last: []

    // What stands in this folder. Some packed files name only the files, so folders are made from their names.
    readonly property var rows: {
        const start = inside ? inside + "/" : "";
        const found = new Map();
        for (const one of items) {
            if (!one.name.startsWith(start))
                continue;
            const [name, ...rest] = one.name.slice(start.length).split("/");
            if (!name)
                continue;
            const row = found.get(name) ?? {
                name,
                path: start + name,
                folder: false,
                size: 0
            };
            row.folder = row.folder || rest.length > 0 || one.folder;
            row.size += one.size;
            found.set(name, row);
        }
        return [...found.values()].sort((a, b) => b.folder - a.folder || a.name.localeCompare(b.name));
    }

    function open(address: string): void {
        file = address.startsWith("file://") ? decodeURIComponent(address.slice(7)) : address;
        items = [];
        inside = trouble = made = "";
        locked = false;
        if (!file)
            return;
        listing.command = [tool, "list", file];
        listing.running = true;
    }

    // Everything, or only these. The word goes through the pipe, where no other program can read it.
    function take(folder: string, names: var, word: string): void {
        if (busy || !file)
            return;
        last = [folder, names];
        trouble = made = "";
        locked = false;
        taking.word = word;
        taking.command = [tool, "take", file, folder, ...names];
        taking.running = true;
    }

    function again(word: string): void {
        take(last[0], last[1], word);
    }

    // Only what was made by this, never the packed file.
    function show(): void {
        if (made)
            Quickshell.execDetached(["wisos-files", "--show", "file://" + made.split("/").map(encodeURIComponent).join("/")]);
    }

    // Our own window for choosing, as every program gets it.
    function choose(): void {
        opening.running = true;
    }

    function takeTo(names: var): void {
        if (placing.running)
            return;
        placing.names = names;
        placing.running = true;
    }

    Process {
        id: opening

        command: ["kdialog", "--title", qsTr("Open a packed file"), "--getopenfilename", packed.file ? packed.folder : Quickshell.env("HOME"), "application/zip application/x-7z-compressed application/vnd.rar application/x-tar application/x-compressed-tar application/x-xz-compressed-tar application/x-bzip2-compressed-tar application/x-zstd-compressed-tar"]
        stdout: StdioCollector {
            id: opened
        }
        onExited: code => {
            if (code === 0 && opened.text.trim())
                packed.open(opened.text.trim());
        }
    }

    Process {
        id: placing

        property var names: []

        command: ["kdialog", "--title", qsTr("Unpack to"), "--getexistingdirectory", packed.folder]
        stdout: StdioCollector {
            id: goal
        }
        onExited: code => {
            if (code === 0 && goal.text.trim())
                packed.take(goal.text.trim(), names, "");
        }
    }

    Process {
        id: listing

        stdout: StdioCollector {
            id: told
        }
        onExited: code => {
            try {
                const all = JSON.parse(told.text);
                packed.items = all.items;
                packed.count = all.count;
                packed.bytes = all.bytes;
                packed.cut = all.cut;
            } catch (error) {
                packed.trouble = code === 3 ? qsTr("Even the names in this file are locked. WisOs cannot open this kind yet.") : qsTr("This file cannot be opened. It may be damaged, or not be a packed file.");
            }
        }
    }

    Process {
        id: taking

        property string word: ""

        stdinEnabled: true
        stdout: StdioCollector {
            id: place
        }
        onStarted: {
            write(word + "\n");
            word = "";
            stdinEnabled = false;
        }
        onExited: code => {
            stdinEnabled = true;
            if (code === 0)
                packed.made = place.text.trim();
            else if (code === 3)
                packed.locked = true;
            else
                packed.trouble = qsTr("Not unpacked. Is there room, and may you write in this folder? Nothing was changed.");
        }
    }
}
