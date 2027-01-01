// The printers of this PC, for every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: printers

    readonly property string tool: "/usr/lib/wisos/shell-print"
    property bool watching: false
    property bool known: false
    // Each: name, state ("ready", "printing", "stopped"), usual.
    property var all: []
    property var jobs: []
    property var nearby: []
    property string trouble: ""
    readonly property bool busy: doing.running
    readonly property bool searching: looking.running

    onWatchingChanged: if (watching) {
        asking.running = true;
        search();
    }

    function search(): void {
        looking.running = true;
    }

    // "use", "test", "add", "remove", "go" with a printer; "cancel" with a job.
    function act(what: string, name: string): void {
        if (doing.running)
            return;
        trouble = "";
        doing.command = [tool, what, name];
        doing.running = true;
    }

    function troubleOf(what: string): string {
        if (what === "add")
            return qsTr("It could not be added. Either the password was not given, or the printer did not answer.");
        if (what === "test")
            return qsTr("The page could not be sent to this printer.");
        return qsTr("Nothing was changed.");
    }

    Process {
        id: asking

        command: [printers.tool, "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const now = JSON.parse(text);
                    printers.all = now.printers;
                    printers.jobs = now.jobs;
                } catch (error) {
                    // What was true stays; "known" says the rest.
                }
            }
        }
        onExited: code => printers.known = code === 0
    }

    Process {
        id: looking

        command: [printers.tool, "nearby"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    printers.nearby = JSON.parse(text);
                } catch (error) {
                    printers.nearby = [];
                }
            }
        }
    }

    Process {
        id: doing

        onExited: code => {
            if (code !== 0)
                printers.trouble = printers.troubleOf(command[1]);
            asking.running = true;
            if (["add", "remove"].includes(command[1]))
                printers.search();
        }
    }

    // Only while somebody looks at the page.
    Timer {
        interval: 4000
        repeat: true
        running: printers.watching
        onTriggered: asking.running = true
    }
}
