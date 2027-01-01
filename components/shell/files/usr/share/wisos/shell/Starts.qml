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

    // For one ending, such as "epub": who can open it, and who does.
    property var ending: null
    property string word: ""

    function find(text: string): void {
        word = text.trim().replace(/^[*.]+/, "").toLowerCase();
        ending = null;
        if (word && !finding.running)
            finding.running = true;
    }

    function opensWith(id: string): void {
        ending = Object.assign({}, ending, {
            now: id
        });
        tell(["opens", word, id]);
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
        id: finding

        property string about: ""

        command: [starts.tool, "ending", starts.word]
        onStarted: about = starts.word
        stdout: StdioCollector {
            onStreamFinished: {
                // Somebody typed on meanwhile.
                if (finding.about !== starts.word)
                    return;
                try {
                    starts.ending = JSON.parse(text);
                } catch (error) {
                    starts.ending = null;
                }
            }
        }
        onExited: if (about !== starts.word && starts.word)
            Qt.callLater(() => finding.running = true)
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
