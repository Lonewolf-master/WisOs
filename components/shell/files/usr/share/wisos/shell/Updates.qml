// Updates of this PC, for every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: updates

    readonly property string tool: "/usr/lib/wisos/shell-updates"
    // Empty until the first answer: nothing is claimed before it is known.
    property var now: null
    property string trouble: ""
    readonly property bool busy: doing.running || (now?.busy ?? false)
    readonly property var waiting: now?.waiting ?? []
    readonly property int repairs: waiting.filter(one => one.security).length

    function refresh(): void {
        asking.running = true;
    }

    // "install", "auto" or "auto-".
    function set(what: string): void {
        go([tool, "set", what]);
    }

    function check(): void {
        go([tool, "check"]);
    }

    function go(words: var): void {
        if (busy)
            return;
        trouble = "";
        doing.command = words;
        doing.running = true;
    }

    Process {
        id: asking

        command: [updates.tool, "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    updates.now = JSON.parse(text);
                } catch (error) {
                    updates.now = null;
                    updates.trouble = qsTr("It is not known now whether updates wait.");
                }
            }
        }
    }

    Process {
        id: doing

        onExited: code => {
            if (code !== 0)
                updates.trouble = qsTr("Nothing was changed: the password was not given, or another program installs something now.");
            asking.running = true;
        }
    }

    // Only while apt works.
    Timer {
        interval: 3000
        repeat: true
        running: updates.now?.busy ?? false
        onTriggered: updates.refresh()
    }
}
