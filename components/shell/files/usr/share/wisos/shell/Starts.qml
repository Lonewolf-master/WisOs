// Which programs start by themselves, and which one opens what. Read while the page is open.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: starts

    readonly property string tool: "/usr/lib/wisos/shell-programs"
    property var starting: []
    property var opens: []
    property string trouble: ""
    property var waiting: []

    function refresh(): void {
        if (!doing.running)
            asking.running = true;
    }

    function start(id: string, on: bool): void {
        starting = starting.map(one => one.id === id ? Object.assign({}, one, {
                on
            }) : one);
        tell(["start", id, on ? "on" : "off"]);
    }

    function add(id: string): void {
        tell(["add", id.endsWith(".desktop") ? id : id + ".desktop"]);
    }

    function remove(id: string): void {
        tell(["remove", id]);
    }

    function open(kind: string, id: string): void {
        // Shown at once; what is true is read afterwards.
        opens = opens.map(one => one.kind === kind ? Object.assign({}, one, {
                now: id
            }) : one);
        tell(["open", kind, id]);
    }

    function tell(words: var): void {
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

    Process {
        id: asking

        command: [starts.tool, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                // A change that was made meanwhile is asked about again.
                if (doing.running || starts.waiting.length)
                    return;
                try {
                    const found = JSON.parse(text);
                    starts.starting = found.starts;
                    starts.opens = found.opens;
                } catch (error) {
                    starts.trouble = qsTr("The programs of this PC cannot be read.");
                }
            }
        }
    }

    Process {
        id: doing

        onExited: code => {
            starts.trouble = code === 0 ? "" : qsTr("This could not be changed.");
            if (starts.waiting.length)
                starts.next();
            else
                asking.running = true;
        }
    }
}
