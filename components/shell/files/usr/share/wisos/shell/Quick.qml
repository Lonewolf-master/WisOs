// The quick controls: which there are, in which order, and what they ask of the system.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: quick

    readonly property string tool: "/usr/lib/wisos/shell-quick"
    // The panels that Extras.qml draws.
    readonly property var panels: ["bluetooth", "screens", "ease", "share", "speakers", "vpn", "night", "arrange", "desks", "corners", "stack", "side", "speak", "island"]
    readonly property var names: ({
            wifi: qsTr("Wi-Fi"),
            bluetooth: qsTr("Bluetooth"),
            airplane: qsTr("Airplane mode"),
            calm: qsTr("Do not disturb"),
            night: qsTr("Night light"),
            power: qsTr("Save power"),
            screens: qsTr("Second screen"),
            share: qsTr("Send files"),
            ease: qsTr("Ease of use"),
            vpn: qsTr("Private network")
        })
    // All of them in the user's order; the hidden ones keep their place.
    property var order: Object.keys(names)
    property var hidden: []
    readonly property var shown: order.filter(one => !hidden.includes(one))

    property var now: ({})
    readonly property bool airplaneThere: now.airplane?.there ?? false
    readonly property bool airplane: now.airplane?.on ?? false
    readonly property var vpns: now.vpns ?? []
    readonly property var screens: now.screens?.names ?? []
    // Those that show a picture, each with its sizes.
    readonly property var outputs: now.outputs ?? []
    readonly property string arrangement: now.screens?.now ?? "one"
    readonly property bool sticky: now.sticky ?? false
    readonly property bool reader: now.reader ?? false
    property int warmth: 4500
    property var near: []
    readonly property bool looking: seeking.running
    readonly property bool busy: doing.running
    // What the last order came to, in words; empty when all went well.
    property string trouble: ""
    // Seconds until a new arrangement of screens goes back by itself.
    property int backIn: 0
    property var waiting: []

    // Asked when somebody looks and after each change, never all the time.
    function refresh(): void {
        asking.running = true;
    }

    function lookAround(): void {
        seeking.running = true;
    }

    // One order after the other, so that two quick clicks do not cross.
    function ask(words: var, sorry: string): void {
        waiting = [...waiting, {
                words,
                sorry
            }];
        next();
    }

    function next(): void {
        if (doing.running || !waiting.length)
            return;
        const [first, ...rest] = waiting;
        waiting = rest;
        trouble = "";
        doing.order = first;
        doing.command = [tool, ...first.words];
        doing.running = true;
    }

    function toggleAirplane(): void {
        ask(["airplane", airplane ? "off" : "on"], qsTr("Not every radio could be switched."));
    }

    function toggleVpn(one: var): void {
        ask(["vpn", one.id, one.on ? "off" : "on"], qsTr("%1 could not be reached.").arg(one.name));
    }

    function toggleSticky(): void {
        ask(["sticky", sticky ? "off" : "on"], qsTr("This did not work."));
    }

    function press(what: string): void {
        ask(["press", what], qsTr("This did not work."));
    }

    function setWarmth(kelvin: int): void {
        warmth = Math.max(2000, Math.min(6500, kelvin));
        soon.restart();
    }

    function setScreens(what: string): void {
        backIn = 0;
        ask(["screens", what], what === "same" ? qsTr("These two screens have no size in common, so they cannot show the same picture.") : qsTr("The screens did not change."));
    }

    function setScreen(name: string, what: string, to: string): void {
        backIn = 0;
        ask(["screen", name, what, to], qsTr("The screen did not change."));
    }

    function keepScreens(): void {
        backIn = 0;
    }

    function send(one: var): void {
        Quickshell.execDetached([tool, "send", one.id]);
    }

    function move(what: string, by: int): void {
        const from = order.indexOf(what);
        const to = from + by;
        if (from < 0 || to < 0 || to >= order.length)
            return;
        const all = [...order];
        all.splice(to, 0, ...all.splice(from, 1));
        order = all;
        remember();
    }

    function toggleHidden(what: string): void {
        hidden = hidden.includes(what) ? hidden.filter(one => one !== what) : [...hidden, what];
        remember();
    }

    function asNew(): void {
        order = Object.keys(names);
        hidden = [];
        remember();
    }

    function remember(): void {
        saved.setText(JSON.stringify({
            order,
            hidden
        }) + "\n");
    }

    Component.onCompleted: {
        try {
            const mine = JSON.parse(saved.text());
            const known = Object.keys(names);
            const kept = [...new Set(mine.order)].filter(one => known.includes(one));
            // A control that came with an update stands at the end.
            order = [...kept, ...known.filter(one => !kept.includes(one))];
            hidden = mine.hidden.filter(one => known.includes(one));
        } catch (error) {
            // Nothing chosen yet.
        }
    }

    FileView {
        id: saved

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/wisos-controls.json`
        blockLoading: true
        printErrors: false
    }

    Process {
        id: asking

        command: [quick.tool, "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    quick.now = JSON.parse(text);
                    if (!soon.running)
                        quick.warmth = quick.now.warmth;
                } catch (error) {
                    // No answer: what is shown stays.
                }
            }
        }
    }

    Process {
        id: seeking

        command: [quick.tool, "near"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    quick.near = JSON.parse(text);
                } catch (error) {
                    quick.near = [];
                }
            }
        }
    }

    Process {
        id: doing

        property var order: null

        onExited: code => {
            quick.trouble = code === 0 ? "" : order.sorry;
            // A screen without a picture cannot be answered, so silence means "go back".
            if (code === 0 && ["screens", "screen"].includes(order.words[0]) && order.words[1] !== "back")
                quick.backIn = 15;
            later.restart();
            Qt.callLater(quick.next);
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: quick.backIn > 0
        onTriggered: {
            quick.backIn--;
            if (quick.backIn === 0)
                quick.ask(["screens", "back"], qsTr("The screens did not go back."));
        }
    }

    Timer {
        id: soon

        interval: 250
        onTriggered: quick.ask(["warmth", String(quick.warmth)], qsTr("This did not work."))
    }

    Timer {
        id: later

        interval: 700
        onTriggered: quick.refresh()
    }
}
