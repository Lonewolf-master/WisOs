// A document that is read: choosing and printing it. For every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: reader

    property string file: ""
    readonly property string name: file.replace(/^.*\//, "")
    readonly property url address: file ? "file://" + file.split("/").map(encodeURIComponent).join("/") : ""
    property string said: ""
    readonly property bool printing: paper.running

    function open(path: string): void {
        said = "";
        file = path.startsWith("file://") ? decodeURIComponent(path.slice(7)) : path;
    }

    function choose(): void {
        opening.running = true;
    }

    // The printer of the user, as it is set in Settings.
    function toPaper(): void {
        if (!file || printing)
            return;
        said = "";
        paper.command = ["lp", "-t", name, "--", file];
        paper.running = true;
    }

    Process {
        id: opening

        command: ["kdialog", "--title", qsTr("Open a PDF"), "--getopenfilename", reader.file ? reader.file.replace(/\/[^/]*$/, "") || "/" : Quickshell.env("HOME"), "application/pdf"]
        stdout: StdioCollector {
            id: opened
        }
        onExited: code => {
            if (code === 0 && opened.text.trim())
                reader.open(opened.text.trim());
        }
    }

    Process {
        id: paper

        onExited: code => reader.said = code === 0 ? qsTr("Sent to the printer.") : qsTr("Not printed. Is there a printer in Settings?")
    }
}
