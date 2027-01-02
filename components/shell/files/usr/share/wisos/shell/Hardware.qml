// The devices of this PC and what went wrong since it started. Looks only when asked.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: hardware

    readonly property string tool: "/usr/lib/wisos/shell-devices"
    property var parts: []
    property var troubles: []
    // Some users may only see what their own programs wrote.
    property bool mine: false
    property string trouble: ""
    readonly property bool busy: listing.running || reading.running

    readonly property var kinds: ({
            picture: qsTr("Graphics"),
            sound: qsTr("Sound"),
            network: qsTr("Network"),
            wireless: qsTr("Wireless"),
            camera: qsTr("Camera"),
            storage: qsTr("Storage"),
            input: qsTr("Keyboard, mouse and touch"),
            printer: qsTr("Printers"),
            other: qsTr("Other USB devices"),
            usb: qsTr("USB ports"),
            board: qsTr("Parts of the main board")
        })

    function look(): void {
        trouble = "";
        listing.running = reading.running = true;
    }

    // What someone who helps needs. No serial numbers, and nothing leaves the PC by itself.
    function report(): string {
        return [...parts.map(one => `${kinds[one.kind]}: ${one.maker} ${one.name} [${one.code}] ${one.driver || "no driver"}`), "", ...troubles.map(one => `${one.count}x ${one.who}: ${one.what}`)].join("\n");
    }

    Process {
        id: listing

        command: [hardware.tool, "parts"]
        stdout: StdioCollector {
            id: told
        }
        onExited: code => {
            try {
                hardware.parts = JSON.parse(told.text);
            } catch (error) {
                hardware.trouble = qsTr("The devices cannot be read.");
            }
        }
    }

    Process {
        id: reading

        command: [hardware.tool, "problems"]
        stdout: StdioCollector {
            id: wrote
        }
        onExited: code => {
            try {
                const all = JSON.parse(wrote.text);
                hardware.mine = all.seen === "mine";
                hardware.troubles = all.items;
            } catch (error) {
                hardware.trouble = qsTr("The messages of the system cannot be read.");
            }
        }
    }
}
