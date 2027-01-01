// How the drives of this PC are, for every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: drives

    property var all: []

    function refresh(): void {
        asking.running = true;
    }

    function words(one: var): string {
        const more = [];
        if (one.degrees !== null)
            more.push(qsTr("%1 °C").arg(one.degrees));
        if (one.hours !== null)
            more.push(qsTr("ran for %1 days in all").arg(Math.round(one.hours / 24)));
        const state = one.state === "good" ? qsTr("Healthy") : one.state === "bad" ? qsTr("This drive reports damage. Back up your files now.") : qsTr("This drive does not say how it is");
        return [state, ...more].join(", ");
    }

    Process {
        id: asking

        command: ["/usr/lib/wisos/shell-drives"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    drives.all = JSON.parse(text);
                } catch (error) {
                    drives.all = [];
                }
            }
        }
    }
}
