// What runs on this PC and how much it uses. Only looks while a window asks for it.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: running

    readonly property string tool: "/usr/lib/wisos/shell-tasks"
    property bool wanted: false
    property var now: null
    // The last two minutes, for the lines.
    property var past: []

    // Its own name and icon, when the program is known.
    function entry(name: string): var {
        return DesktopEntries.byId(name) ?? DesktopEntries.heuristicLookup(name);
    }

    function end(pids: var, force: bool): void {
        Quickshell.execDetached([tool, force ? "force" : "end", ...pids.map(String)]);
    }

    Process {
        running: running.wanted
        command: [running.tool, "watch", "2"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    running.now = JSON.parse(line);
                    running.past = [...running.past, running.now].slice(-60);
                } catch (error) {
                    // Half a line while it ends.
                }
            }
        }
    }
}
