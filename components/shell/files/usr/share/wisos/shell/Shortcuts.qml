// The key combinations that somebody may want to change. For every design.
pragma Singleton

import QtQuick
import Quickshell
import org.wisos.engine

Singleton {
    id: shortcuts

    readonly property alias all: engine.all
    // One that belongs to something else: what it is wanted for, and whose it is.
    property var conflict: null
    // The one that waits for its keys, as "part/what".
    property string waits: ""

    // Each: the program that does it, its name there, and ours.
    readonly property var known: [["org.wisos.programs.desktop", "_launch", qsTr("Open the programs")], ["org.wisos.clipboard.desktop", "_launch", qsTr("Copied texts")], ["ksmserver", "Lock Session", qsTr("Lock the screen")], ["ksmserver", "Log Out", qsTr("Sign out")], ["org.kde.spectacle.desktop", "_launch", qsTr("Screenshot")], ["org.kde.spectacle.desktop", "RectangularRegionScreenShot", qsTr("Screenshot of a part")], ["KDE Keyboard Layout Switcher", "Switch to Next Keyboard Layout", qsTr("Next keyboard layout")], ["kwin", "Overview", qsTr("All windows")], ["kwin", "Grid View", qsTr("All desktops")], ["kwin", "Show Desktop", qsTr("Show the desktop")], ["kwin", "Walk Through Windows", qsTr("Next window")], ["kwin", "Window Close", qsTr("Close the window")], ["kwin", "Window Maximize", qsTr("Make the window large")], ["kwin", "Window Minimize", qsTr("Put the window away")], ["kwin", "Window Fullscreen", qsTr("Window over the full screen")], ["kwin", "Window Quick Tile Left", qsTr("Window to the left half")], ["kwin", "Window Quick Tile Right", qsTr("Window to the right half")], ["kwin", "WisOs Snap Layouts", qsTr("Choose a place for the window")], ["kwin", "Switch One Desktop to the Left", qsTr("Desktop on the left")], ["kwin", "Switch One Desktop to the Right", qsTr("Desktop on the right")], ["kwin", "view_zoom_in", qsTr("Magnify")], ["kwin", "view_zoom_out", qsTr("Magnify less")]]

    function refresh(): void {
        engine.refresh();
    }

    function set(part: string, what: string, key: int): void {
        conflict = null;
        engine.set(part, what, key, false);
    }

    function setAnyway(): void {
        const one = conflict;
        conflict = null;
        if (one)
            engine.set(one.part, one.what, one.key, true);
    }

    function reset(part: string, what: string): void {
        conflict = null;
        engine.reset(part, what);
    }

    // The key has a window on it, on most keyboards.
    function plain(keys: string): string {
        return keys.replace("Meta", qsTr("Windows key")).split("+").join(" + ");
    }

    Combos {
        id: engine

        wanted: shortcuts.known.map(one => ({
                    part: one[0],
                    what: one[1],
                    name: one[2]
                }))
        onTaken: (part, what, key, owner, called) => shortcuts.conflict = {
            part,
            what,
            key,
            owner: shortcuts.known.find(one => one[1] === owner && owner !== "_launch")?.[2] ?? called,
            keys: shortcuts.plain(engine.words(key))
        }
    }
}
