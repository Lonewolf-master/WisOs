// Sums for every calculator of WisOs, with the last ones kept on this PC.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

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
        working.what = asked;
        working.command = ["/usr/lib/wisos/shell-sum", asked];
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

    Process {
        id: working

        property string what: ""

        stdout: StdioCollector {
            onStreamFinished: {
                // An answer for something that was changed meanwhile is not shown.
                if (working.what !== sums.asked)
                    return;
                let all = {
                    trouble: "engine"
                };
                try {
                    all = JSON.parse(text);
                } catch (error) {
                    // Said below.
                }
                sums.result = all.result ?? "";
                sums.trouble = all.trouble ?? "";
                sums.money = all.money ?? false;
            }
        }
        onExited: if (what !== sums.asked && sums.asked.trim())
            sums.begin()
    }
}
