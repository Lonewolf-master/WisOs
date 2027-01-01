// The copied texts, newest first. They are only read while somebody looks at them.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: clipboard

    property var all: []

    function refresh(): void {
        read.running = true;
    }

    function use(index: int): void {
        Quickshell.execDetached(["wisos-clipboard", "use", String(index)]);
    }

    function forget(): void {
        all = [];
        Quickshell.execDetached(["wisos-clipboard", "forget"]);
    }

    function close(): void {
        all = [];
    }

    Process {
        id: read

        command: ["wisos-clipboard", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    clipboard.all = JSON.parse(text);
                } catch (error) {
                    clipboard.all = [];
                }
            }
        }
    }
}
