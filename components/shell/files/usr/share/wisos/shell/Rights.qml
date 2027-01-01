// What programs from the app store may do, for every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: rights

    readonly property string tool: "/usr/lib/wisos/shell-rights"
    property bool known: false
    // Each: id, name and rights, each of those with id and on.
    property var programs: []
    property string trouble: ""
    readonly property bool busy: doing.running || asking.running

    function refresh(): void {
        asking.running = true;
    }

    function set(program: string, right: string, on: bool): void {
        if (doing.running)
            return;
        trouble = "";
        doing.command = [tool, "set", program, right, on ? "on" : "off"];
        doing.running = true;
    }

    Process {
        id: asking

        command: [rights.tool, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    rights.programs = JSON.parse(text).filter(one => one.rights.length);
                } catch (error) {
                    rights.trouble = qsTr("The list of programs could not be read.");
                }
                rights.known = true;
            }
        }
    }

    Process {
        id: doing

        onExited: code => {
            if (code !== 0)
                rights.trouble = qsTr("Nothing was changed.");
            asking.running = true;
        }
    }
}
