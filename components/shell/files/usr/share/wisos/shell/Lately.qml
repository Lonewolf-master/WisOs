// What was used lately, and what can be done by typing it. For the search of every design.
// All of it stays on this PC.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: lately

    // Program name: how often, and when last.
    property var used: ({})
    property var files: []
    readonly property var programs: Object.keys(used).sort((a, b) => worth(used[b]) - worth(used[a])).map(one => DesktopEntries.byId(one)).filter(one => one && !one.noDisplay)
    readonly property var deeds: [
        {
            name: qsTr("Lock the screen"),
            words: "lock",
            sign: "system-lock-screen",
            act: () => Actions.lock()
        },
        {
            name: qsTr("Sleep"),
            words: "sleep suspend",
            sign: "system-suspend",
            act: () => Actions.sleep()
        },
        {
            name: qsTr("Restart…"),
            words: "restart reboot",
            sign: "system-reboot",
            act: () => Actions.restart()
        },
        {
            name: qsTr("Turn off…"),
            words: "turn off shut down power",
            sign: "system-shutdown",
            act: () => Actions.turnOff()
        },
        {
            name: qsTr("Sign out…"),
            words: "sign out log out leave",
            sign: "system-log-out",
            act: () => Actions.signOut()
        },
        {
            name: qsTr("Another user…"),
            words: "switch user account person",
            sign: "system-switch-user",
            act: () => Actions.otherUser()
        },
        {
            name: qsTr("Take a picture of the screen"),
            words: "screenshot picture capture snip",
            sign: "camera-photo",
            act: () => Actions.start("wisos-screenshot")
        },
        {
            name: qsTr("End a program that hangs…"),
            words: "kill force quit end hang frozen stuck",
            sign: "process-stop",
            act: () => Actions.endProgram()
        },
        {
            name: qsTr("Do not disturb: on or off"),
            words: "disturb quiet focus silence messages notifications",
            sign: "notifications-disabled",
            act: () => Notices.quiet = !Notices.quiet
        },
        {
            name: qsTr("Airplane mode: on or off"),
            words: "airplane flight radio wifi bluetooth",
            sign: "network-flightmode-on",
            act: () => Quick.toggleAirplane()
        },
        {
            name: qsTr("Night light: on or off"),
            words: "night light warm blue",
            sign: "redshift-status-on",
            act: () => Light.toggleNight()
        },
        {
            name: qsTr("Alarms and timers"),
            words: "alarm timer stopwatch clock wake",
            sign: "chronometer",
            act: () => Actions.start("wisos-clock")
        },
        {
            name: qsTr("Empty the bin…"),
            words: "trash bin empty recycle",
            sign: "user-trash",
            act: () => Actions.bin()
        }
    ]

    // Qt has no function of its own for this.
    function gather(pairs: var): var {
        const all = {};
        for (const [name, what] of pairs)
            all[name] = what;
        return all;
    }

    // Often and lately: each week without it halves what it counts.
    function worth(one: var): real {
        return one.times * Math.pow(0.5, (Date.now() - one.last) / 604800000);
    }

    function note(id: string): void {
        if (!remembers)
            return;
        const all = Object.assign({}, used);
        all[id] = {
            times: (all[id]?.times ?? 0) + 1,
            last: Date.now()
        };
        // The forty that count most are enough.
        used = gather(Object.entries(all).sort((a, b) => worth(b[1]) - worth(a[1])).slice(0, 40));
        saved.setText(JSON.stringify(used) + "\n");
    }

    // The user may not want any of this kept; it is one choice for the whole system.
    readonly property bool remembers: !/^\[RecentDocuments\][^[]*^UseRecent=false/m.test(system.text())

    onRemembersChanged: if (!remembers)
        forget();

    function forget(): void {
        used = {};
        files = [];
        saved.setText("{}\n");
    }

    // At least three letters, and each typed word must begin one of theirs.
    function find(text: string): var {
        const asked = text.toLowerCase().trim();
        if (asked.length < 3)
            return [];
        // "timer 10 tea"
        const timer = /^timer\s+(\d{1,4})\s*(?:min\w*\b)?\s*(.*)$/.exec(asked);
        if (timer && Number(timer[1]) > 0)
            return [
                {
                    name: timer[2] ? qsTr("Start a timer: %1 minutes, %2").arg(timer[1]).arg(timer[2]) : qsTr("Start a timer: %1 minutes").arg(timer[1]),
                    sign: "chronometer",
                    act: () => Alarms.order("timer", String(Number(timer[1]) * 60), timer[2])
                }
            ];
        const begins = (all, word) => all.toLowerCase().split(/[\s:,.…()-]+/).some(one => one.startsWith(word));
        const fits = text => asked.split(/\s+/).every(word => begins(text, word));
        const found = deeds.filter(one => fits(one.name + " " + one.words)).slice(0, 2);
        // Then the pages of our Settings. Enter does not take them unasked: a file may be meant.
        const pages = Sections.all.filter(page => fits([page.name, page.words, ...page.rows.map(row => row.name)].join(" "))).map(page => ({
                    name: qsTr("Settings: %1").arg(page.name),
                    sign: page.sign,
                    page: page.id,
                    act: () => Actions.ourSettings(page.id)
                }));
        return [...found, ...pages].slice(0, 3);
    }

    function refresh(): void {
        if (remembers)
            asking.running = true;
    }

    Component.onCompleted: {
        try {
            used = gather(Object.entries(JSON.parse(saved.text())).filter(one => one[1]?.times > 0 && one[1]?.last > 0));
        } catch (error) {
            // Nothing used yet.
        }
    }

    FileView {
        id: system

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/kdeglobals`
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    FileView {
        id: saved

        path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/wisos-lately.json`
        blockLoading: true
        printErrors: false
    }

    Process {
        id: asking

        command: ["/usr/lib/wisos/shell-files", "recent"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    lately.files = JSON.parse(text);
                } catch (error) {
                    lately.files = [];
                }
            }
        }
    }
}
