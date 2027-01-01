// What goes on right now, from any program, for the Island. A program names its
// activity and says how far it is. Only text and a number: no pictures, no links,
// no commands. One that is silent for two minutes is taken away: it may have crashed.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: activities

    readonly property int most: 4
    readonly property int silence: 120000
    property var all: []
    // Shows for some seconds, then goes by itself.
    property string brief: ""

    function show(name: string, title: string, detail: string, percent: int): void {
        const words = text => text.replace(/\s+/g, " ").trim().slice(0, 80);
        if (!name || !words(title))
            return;
        const one = {
            name: name.slice(0, 80),
            title: words(title),
            detail: words(detail),
            percent: percent < 0 || percent > 100 ? -1 : percent,
            seen: Date.now()
        };
        const place = all.findIndex(other => other.name === one.name);
        if (place >= 0)
            all = all.map((other, i) => i === place ? one : other);
        else if (all.length < most)
            all = [...all, one];
    }

    function end(name: string): void {
        all = all.filter(one => one.name !== name);
    }

    function tell(text: string): void {
        brief = text;
        gone.restart();
    }

    Timer {
        id: gone

        interval: 5000
        onTriggered: activities.brief = ""
    }

    Timer {
        interval: 10000
        repeat: true
        running: activities.all.length > 0
        onTriggered: activities.all = activities.all.filter(one => Date.now() - one.seen < activities.silence)
    }

    Connections {
        function onOnBatteryChanged(): void {
            const battery = UPower.displayDevice;
            if (!battery?.isLaptopBattery)
                return;
            const level = Math.round(battery.percentage * 100);
            activities.tell(UPower.onBattery ? qsTr("On battery, %1 %").arg(level) : qsTr("Charging, %1 %").arg(level));
        }

        target: UPower
    }

    IpcHandler {
        target: "activities"

        // Not "show" or "list": quickshell's own command would take those words.
        function put(name: string, title: string, detail: string, percent: int): void {
            activities.show(name, title, detail, percent);
        }

        function end(name: string): void {
            activities.end(name);
        }

        function titles(): string {
            return activities.all.map(one => `${one.name}\t${one.percent}\t${one.title}`).join("\n");
        }
    }
}
