// The user's widgets and where they stand. The same in every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "widgets.js" as Drawings

Singleton {
    id: widgets

    readonly property var names: Drawings.names()
    readonly property var looks: Drawings.looks
    readonly property var colours: Object.keys(Drawings.colours)
    readonly property var groups: ["All", ...new Set(names.map(one => one.group))]
    // Who never chose a widget sees the day, large, in the upper middle.
    readonly property var first: [
        {
            id: 1,
            name: Theme.horizon ? "Large date" : "Tide date",
            look: "Clear",
            colour: "Own",
            middle: true,
            right: 320,
            top: 150
        }
    ]
    readonly property var mine: {
        if (!saved.text().trim())
            return first;
        try {
            const found = JSON.parse(saved.text());
            return found.filter(one => Drawings.find(one.name)).slice(0, 40);
        } catch (error) {
            return [];
        }
    }

    function keep(list): void {
        saved.setText(JSON.stringify(list) + "\n");
    }

    function add(name: string, look: string, colour: string): void {
        const place = mine.length;
        keep([...mine,
            {
                id: Date.now(),
                name,
                look,
                colour,
                // Large ones belong in the middle.
                middle: Drawings.size(Drawings.find(name))[0] > 340,
                // From the right edge, so they stay there on another screen.
                right: 24 + (place % 2) * 180,
                top: 70 + (Math.floor(place / 2) % 4) * 180
            }
        ]);
    }

    function move(id: real, right: int, top: int): void {
        keep(mine.map(one => one.id === id ? Object.assign({}, one, {
                right,
                top,
                middle: false
            }) : one));
    }

    function remove(id: real): void {
        keep(mine.filter(one => one.id !== id));
    }

    Component.onCompleted: Drawings.setup(time => time.toLocaleTimeString(Qt.locale(), Locale.ShortFormat).replace(/\s*[AP]M/i, ""), (time, want) => time.toLocaleDateString(Qt.locale(), [want.weekday ? "dddd" : "", [want.day ? "d" : "", want.month ? "MMMM" : "", want.year ? "yyyy" : ""].filter(one => one).join(" ")].filter(one => one).join(", ")))

    FileView {
        id: saved

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/wisos-widgets.json`
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }
}
