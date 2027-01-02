// What stands in the calendar, for the program and the Island. Reminders come from the
// system, also when nothing of this is open.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: dates

    readonly property string tool: "/usr/lib/wisos/shell-dates"
    property string from: ""
    property string to: ""
    property var all: []
    property string trouble: ""
    property var waiting: []

    signal kept

    function text(day: date): string {
        const two = number => String(number).padStart(2, "0");
        return `${day.getFullYear()}-${two(day.getMonth() + 1)}-${two(day.getDate())}`;
    }

    function on(day: string): var {
        return all.filter(one => one.day === day);
    }

    // The days somebody looks at.
    function look(first: date, last: date): void {
        from = text(first);
        to = text(last);
        refresh();
    }

    function refresh(): void {
        if (!from)
            return;
        // While it still reads, it reads once more afterwards.
        reading.again = reading.running;
        reading.running = true;
    }

    function order(...words): void {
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
        id: reading

        property bool again: false

        command: [dates.tool, "list", dates.from, dates.to]
        onExited: if (again) {
            again = false;
            Qt.callLater(() => reading.running = true);
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    dates.all = JSON.parse(text);
                } catch (error) {
                    // What is shown stays.
                }
            }
        }
    }

    Process {
        id: doing

        onExited: code => {
            dates.trouble = code === 0 ? "" : code === 2 ? qsTr("Write a name, and the time like 9:30.") : qsTr("This could not be saved.");
            if (code === 0)
                dates.kept();
            dates.refresh();
            dates.next();
        }
    }
}
