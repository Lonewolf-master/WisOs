// What the tab at the side can show about this PC. For every design.
pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: gauges

    readonly property var now: Values.all
    // Each: name, how full its ring is, the word below it, more in words, and what a click opens.
    readonly property var all: [
        {
            id: "battery",
            name: qsTr("Battery"),
            there: now.battery >= 0,
            part: now.battery / 100,
            text: qsTr("%1 %").arg(now.battery),
            detail: Charging.on ? (Charging.full ? qsTr("Full, and plugged in") : qsTr("Charging")) : qsTr("On battery"),
            low: now.battery < 15 && !Charging.on
        },
        {
            id: "processor",
            name: qsTr("Processor"),
            there: true,
            part: last / 100,
            text: qsTr("%1 %").arg(last),
            detail: last > 80 ? qsTr("Very busy") : last > 30 ? qsTr("Working") : qsTr("Almost idle"),
            low: false
        },
        {
            id: "memory",
            name: qsTr("Memory"),
            there: now.memory > 0,
            part: now.used / (now.memory || 1),
            text: qsTr("%1 %").arg(Math.round(100 * now.used / (now.memory || 1))),
            detail: qsTr("%1 of %2 GB in use").arg(now.used.toFixed(1)).arg(now.memory.toFixed(0)),
            low: now.used > now.memory * 0.92
        },
        {
            id: "disk",
            name: qsTr("Disk"),
            there: now.disk > 0,
            part: 1 - now.free / (now.disk || 1),
            text: qsTr("%1 %").arg(Math.round(100 - 100 * now.free / (now.disk || 1))),
            detail: qsTr("%1 GB free").arg(Math.round(now.free)),
            low: now.free < now.disk * 0.05
        },
        {
            id: "sound",
            name: qsTr("Sound"),
            there: Sound.there,
            part: Sound.muted ? 0 : Math.min(1, Sound.volume),
            text: qsTr("%1 %").arg(Sound.muted ? 0 : Math.round(Sound.volume * 100)),
            detail: Sound.text,
            low: false
        },
        {
            id: "light",
            name: qsTr("Brightness"),
            there: Light.there,
            part: Light.level,
            text: qsTr("%1 %").arg(Math.round(Light.level * 100)),
            detail: Light.text,
            low: false
        }
    ]
    readonly property int last: now.cpu.length ? now.cpu[now.cpu.length - 1] : 0
    readonly property var shown: Desk.sideShows.map(id => all.find(one => one.id === id)).filter(one => one?.there)

    function toggle(id: string): void {
        Desk.set("sideShows", Desk.sideShows.includes(id) ? Desk.sideShows.filter(one => one !== id) : all.map(one => one.id).filter(one => one === id || Desk.sideShows.includes(one)));
    }

    function open(id: string): void {
        if (id === "battery")
            Actions.panel("power");
        else if (id === "processor" || id === "memory")
            Actions.start("wisos-monitor");
        else if (id === "disk")
            Actions.ourSettings("storage");
        else
            Actions.panel("controls");
    }
}
