// The keyboard layouts of this user.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: layouts

    readonly property string tool: "/usr/lib/wisos/shell-keys"
    property var now: []
    property var all: []
    property string trouble: ""

    function refresh(): void {
        asking.running = true;
    }

    function nameOf(code: string): string {
        return all.find(one => one.code === code)?.name ?? code;
    }

    // Every word that somebody types must begin a word of the name.
    function find(words: string): var {
        const asked = words.trim().toLowerCase().split(/\s+/);
        if (asked.join("").length < 2)
            return [];
        return all.filter(one => {
            const parts = `${one.name} ${one.code}`.toLowerCase().split(/[\s(),:]+/);
            return !now.includes(one.code) && asked.every(word => parts.some(part => part.startsWith(word)));
        }).slice(0, 8);
    }

    function set(codes: var): void {
        if (doing.running || !codes.length)
            return;
        trouble = "";
        now = codes;
        doing.command = [tool, "set", ...codes];
        doing.running = true;
    }

    Process {
        id: asking

        command: [layouts.tool, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const found = JSON.parse(text);
                    layouts.all = found.all;
                    layouts.now = found.now;
                } catch (error) {
                    layouts.trouble = qsTr("The keyboards of this PC cannot be read.");
                }
            }
        }
    }

    Process {
        id: doing

        onExited: code => {
            layouts.trouble = code === 0 ? "" : qsTr("This could not be changed.");
            asking.running = true;
        }
    }
}
