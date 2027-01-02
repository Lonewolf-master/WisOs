// The pages of Settings, and what each of them leads to. "own" is drawn by us; "kcm"
// is a page of KDE's that still does the work, "app" a program.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: sections

    readonly property var all: JSON.parse(table.text())

    // Every word must fit, somewhere on the page.
    function find(words: string): var {
        const asked = words.toLowerCase().split(/\s+/).filter(one => one);
        return all.filter(page => {
            const text = [page.name, page.words, ...page.rows.map(one => one.name), ...Choices.of(page.id).map(one => one.name + " " + one.words)].join(" ").toLowerCase();
            return asked.every(one => text.includes(one));
        });
    }

    function open(row: var): void {
        if (row.kcm)
            Quickshell.execDetached(["kstart", "kcmshell6", row.kcm]);
        else
            Actions.start(row.app);
    }

    // What this PC has: a page or program that is not installed is not offered.
    function there(row: var): bool {
        return !row.app || DesktopEntries.applications.values.length === 0 || DesktopEntries.byId(row.app) !== null;
    }

    FileView {
        id: table

        path: Quickshell.shellPath("settings.json")
        blockLoading: true
    }
}
