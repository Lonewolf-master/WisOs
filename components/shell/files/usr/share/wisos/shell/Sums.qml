// Sums for every calculator of WisOs, with the last ones kept on this PC.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "sums.js" as Rules

Singleton {
    id: sums

    property string asked: ""
    property string result: ""
    property string trouble: ""
    property bool money: false
    property var past: []

    function ask(text: string): void {
        asked = text;
        if (!text.trim()) {
            result = "";
            trouble = "";
            return;
        }
        if (!working.running)
            begin();
    }

    function begin(): void {
        const sum = Rules.prepare(asked);
        working.what = asked;
        working.money = sum.money ?? false;
        if (sum.trouble) {
            working.say("", sum.trouble);
            return;
        }
        working.slow = false;
        working.ended = false;
        working.command = sum.words;
        working.running = true;
    }

    function keep(): void {
        if (!result || trouble)
            return;
        past = [{
                sum: asked,
                result
            }, ...past.filter(one => one.sum !== asked)].slice(0, 50);
        saved.setText(JSON.stringify(past) + "\n");
    }

    function forget(): void {
        past = [];
        saved.setText("[]\n");
    }

    function copy(text: string): void {
        Quickshell.clipboardText = text;
    }

    Component.onCompleted: {
        try {
            past = JSON.parse(saved.text()).filter(one => typeof one?.sum === "string" && typeof one.result === "string");
        } catch (error) {
            // Nothing worked out yet.
        }
    }

    FileView {
        id: saved

        path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/wisos-sums.json`
        blockLoading: true
        printErrors: false
    }

    // A sum such as 9^9^9 would go on for ever.
    Timer {
        interval: 5000
        running: working.running
        onTriggered: {
            working.slow = true;
            working.running = false;
        }
    }

    Process {
        id: working

        // A point is a point, also where people write a comma.
        environment: ({
                LC_ALL: "C.UTF-8"
            })

        property string what: ""
        property bool money: false
        property bool slow: false
        property bool ended: false

        function say(result: string, trouble: string): void {
            // An answer for something that was changed meanwhile is not shown.
            if (what !== sums.asked)
                return;
            sums.result = result;
            sums.trouble = trouble;
            sums.money = money && !trouble;
        }

        stdout: StdioCollector {
            id: said
        }
        onExited: code => {
            ended = true;
            const result = slow ? "" : Rules.result(said.text, code === 0);
            say(result, result ? "" : slow ? "long" : "words");
            if (what !== sums.asked && sums.asked.trim())
                sums.begin();
        }
        // The engine is not there at all.
        onRunningChanged: if (!running && !ended)
            say("", "engine")
    }
}
