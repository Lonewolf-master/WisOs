// The clock of this PC itself: its time zone, and whether it is set from the internet.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: hours

    property string zone: ""
    property bool byItself: false
    property bool canByItself: false
    property bool exact: false
    property string trouble: ""

    function refresh(): void {
        asking.running = true;
    }

    function setZone(name: string): void {
        act(["set-timezone", name]);
    }

    function setByItself(on: bool): void {
        act(["set-ntp", on ? "true" : "false"]);
    }

    // Like 2027-01-31 18:05. Says whether that is a time at all.
    function setTime(text: string): bool {
        const found = text.trim().match(/^(\d{4})-(\d\d)-(\d\d) (\d\d):(\d\d)$/);
        if (!found)
            return false;
        const [year, month, day, hour, minute] = found.slice(1).map(Number);
        const date = new Date(year, month - 1, day, hour, minute);
        if (year < 2026 || date.getMonth() !== month - 1 || date.getDate() !== day || hour > 23 || minute > 59)
            return false;
        act(["set-time", `${text.trim()}:00`]);
        return true;
    }

    // The system asks for a password itself where one is needed.
    function act(words: var): void {
        if (doing.running)
            return;
        trouble = "";
        doing.command = ["timedatectl", ...words];
        doing.running = true;
    }

    Process {
        id: asking

        command: ["timedatectl", "show"]
        environment: ({
                LC_ALL: "C"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                const all = {};
                for (const line of text.split("\n"))
                    all[line.split("=")[0]] = line.split("=").slice(1).join("=");
                hours.zone = all.Timezone ?? "";
                hours.canByItself = all.CanNTP === "yes";
                hours.byItself = all.NTP === "yes";
                hours.exact = all.NTPSynchronized === "yes";
            }
        }
    }

    Process {
        id: doing

        onExited: code => {
            hours.trouble = code === 0 ? "" : qsTr("This could not be changed.");
            asking.running = true;
        }
    }
}
