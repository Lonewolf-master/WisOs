// The language of programs, and the country for dates, numbers and money.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: tongue

    readonly property string tool: "/usr/lib/wisos/shell-language"
    property string language: ""
    property string country: ""
    property var all: []
    property bool busy: doing.running
    property bool changed: false
    property string trouble: ""

    function refresh(): void {
        asking.running = true;
    }

    function choose(what: string, code: string): void {
        if (doing.running)
            return;
        trouble = "";
        doing.command = [tool, what, code];
        doing.running = true;
    }

    // In its own language first; people look for that one.
    function nameOf(code: string, land: bool): string {
        const own = Qt.locale(code.replace(/\..*|@.*/g, ""));
        const one = all.find(each => each.code === code);
        const name = land ? own.nativeTerritoryName : own.nativeLanguageName;
        const english = (land ? one?.country : one?.language) ?? "";
        return !name || own.name === "C" ? english || code : name;
    }

    function find(words: string, land: bool): var {
        const asked = words.trim().toLowerCase();
        if (asked.length < 2)
            return [];
        return all.filter(one => [one.language, one.country, nameOf(one.code, land), one.code].some(name => name.toLowerCase().startsWith(asked))).slice(0, 8);
    }

    Process {
        id: asking

        command: [tongue.tool, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const found = JSON.parse(text);
                    tongue.all = found.all;
                    tongue.language = found.language;
                    tongue.country = found.country;
                } catch (error) {
                    tongue.trouble = qsTr("The languages of this PC cannot be read.");
                }
            }
        }
    }

    Process {
        id: doing

        onExited: code => {
            tongue.trouble = code === 0 ? "" : qsTr("This was not changed.");
            tongue.changed = tongue.changed || code === 0;
            asking.running = true;
        }
    }
}
