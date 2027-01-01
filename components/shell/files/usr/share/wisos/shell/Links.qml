// The networks this PC knows, for every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: links

    readonly property string tool: "/usr/lib/wisos/shell-links"
    // Each: id, name, kind, auto, on, fixed, address, gateway, dns.
    property var all: []
    property bool known: false
    property string trouble: ""
    readonly property bool busy: doing.running
    signal done(good: bool)

    function refresh(): void {
        asking.running = true;
    }

    function act(words: var): void {
        if (doing.running)
            return;
        trouble = "";
        doing.command = [tool, ...words];
        doing.running = true;
    }

    Process {
        id: asking

        command: [links.tool, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    links.all = JSON.parse(text).sort((a, b) => b.on - a.on || a.name.localeCompare(b.name));
                    links.known = true;
                } catch (error) {
                    links.trouble = qsTr("The networks could not be read.");
                }
            }
        }
    }

    Process {
        id: doing

        onExited: code => {
            if (code !== 0)
                links.trouble = command[1] === "fixed" ? qsTr("This did not work. Check the three numbers; they look like 192.168.1.20/24, 192.168.1.1 and 1.1.1.1.") : command[1] === "import" ? qsTr("This file could not be used for a private network.") : qsTr("This was not changed.");
            links.done(code === 0);
            asking.running = true;
        }
    }
}
