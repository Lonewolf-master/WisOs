// Wi-Fi for every design, through our own engine.
pragma Singleton

import QtQuick
import Quickshell
import org.wisos.engine

Singleton {
    id: wifi

    readonly property alias there: radio.there
    readonly property alias on: radio.on
    readonly property alias name: radio.name
    property alias watching: radio.watching
    // By quarters of strength, or they would change places all the time.
    readonly property var all: [...radio.all].sort((a, b) => b.connected - a.connected || b.known - a.known || Math.round(b.strength * 4) - Math.round(a.strength * 4) || a.name.localeCompare(b.name))

    signal failed(string which, bool password)

    function turn(to: bool): void {
        radio.on = to;
    }

    function join(which: string, password: string): void {
        radio.join(which, password);
    }

    function leave(): void {
        radio.leave();
    }

    Radio {
        id: radio

        onFailed: (which, password) => wifi.failed(which, password)
    }
}
