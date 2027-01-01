// The firewall of this PC, for every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: wall

    readonly property string tool: "/usr/lib/wisos/shell-wall"
    property bool known: false
    property bool on: false
    property var open: []
    // Openings that were made elsewhere, as the firewall writes them.
    property var others: []
    property string trouble: ""
    readonly property bool busy: doing.running

    function refresh(): void {
        asking.running = true;
    }

    // "on", "off", a door, or a door with "-" to close it.
    function set(what: string): void {
        if (doing.running)
            return;
        trouble = "";
        doing.command = [tool, "set", what];
        doing.running = true;
    }

    Process {
        id: asking

        command: [wall.tool, "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const now = JSON.parse(text);
                    wall.on = now.on;
                    wall.open = now.open;
                    wall.others = now.others;
                    wall.known = true;
                } catch (error) {
                    // Never show "off" or "on" without knowing it.
                    wall.known = false;
                    wall.trouble = qsTr("The firewall did not answer, so its state is not known.");
                }
            }
        }
    }

    Process {
        id: doing

        onExited: code => {
            if (code !== 0)
                wall.trouble = qsTr("Nothing was changed: the password was not given, or the firewall refused.");
            asking.running = true;
        }
    }
}
