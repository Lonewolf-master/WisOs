// Whether the PC takes power, for the Island of every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: charging

    // Only for our tests: a virtual PC has no battery.
    property int pretended: -1
    readonly property var battery: UPower.displayDevice?.isLaptopBattery ? UPower.displayDevice : null
    readonly property bool on: pretended >= 0 || (battery !== null && !UPower.onBattery)
    readonly property int level: pretended >= 0 ? pretended : Math.round((battery?.percentage ?? 0) * 100)
    readonly property bool full: level >= 100
    // The first seconds after plugging in.
    property bool fresh: false
    // Moves on about once a second: a picture that never rests would cost what it celebrates.
    property int step: 0
    // At sign-in the cable may be in already. That is no news.
    property bool settled: false

    onOnChanged: {
        fresh = on && settled;
        if (!fresh)
            return;
        calm.restart();
        if (Theme.sounds)
            Quickshell.execDetached(["pw-play", `/usr/share/sounds/wisos/charging-${Theme.horizon ? "horizon" : "waterline"}.oga`]);
    }

    Timer {
        interval: 4000
        running: true
        onTriggered: charging.settled = true
    }

    Timer {
        id: calm

        interval: 4000
        onTriggered: charging.fresh = false
    }

    Timer {
        interval: charging.fresh ? 180 : 1000
        repeat: true
        running: charging.on && !charging.full && Theme.moves
        onTriggered: charging.step = (charging.step + 1) % 4
    }

    IpcHandler {
        target: "charging"

        // 0 to 100, or -1 for the real battery.
        function pretend(level: int): void {
            charging.pretended = Math.max(-1, Math.min(100, level));
        }

        function state(): string {
            return `${charging.on} ${charging.level} ${charging.fresh}`;
        }
    }
}
