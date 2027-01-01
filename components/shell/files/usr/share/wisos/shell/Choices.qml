// The simple choices of Settings, read once and again after each change.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: choices

    readonly property string tool: "/usr/lib/wisos/shell-choices"
    property var all: []
    property string trouble: ""
    property var waiting: []

    function of(page: string): var {
        return all.filter(one => one.page === page);
    }

    function set(id: string, option: string): void {
        // Shown at once; what is true is read afterwards.
        all = all.map(one => one.id === id ? Object.assign({}, one, {
                now: option
            }) : one);
        waiting = [...waiting.filter(one => one[0] !== id), [id, option]];
        next();
    }

    function next(): void {
        if (doing.running || !waiting.length)
            return;
        doing.command = [tool, "set", ...waiting[0]];
        waiting = waiting.slice(1);
        doing.running = true;
    }

    Component.onCompleted: asking.running = true

    Process {
        id: asking

        command: [choices.tool, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    // A change that was made meanwhile is asked about again.
                    if (!doing.running && !choices.waiting.length)
                        choices.all = JSON.parse(text);
                } catch (error) {
                    choices.trouble = qsTr("The settings of this PC cannot be read.");
                }
            }
        }
    }

    Process {
        id: doing

        onExited: code => {
            choices.trouble = code === 0 ? "" : qsTr("This could not be changed.");
            if (choices.waiting.length)
                choices.next();
            else
                asking.running = true;
        }
    }
}
