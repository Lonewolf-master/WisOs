// What each program may do with its messages. The desktop and Settings are two programs,
// so this stands in a file that both of them watch. Names only, never what a message says.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: senders

    // Each: name, and how: "show", "quiet" (only in the list) or "none".
    property var programs: []

    function how(name: string): string {
        return programs.find(one => one.name === name)?.how ?? "show";
    }

    // A program that sends its first message from now on stands in Settings.
    function meet(name: string): void {
        fresh();
        if (name && name.length <= 80 && !programs.some(one => one.name === name) && programs.length < 100)
            keep([...programs, {
                    name,
                    how: "show"
                }]);
    }

    function set(name: string, how: string): void {
        fresh();
        if (programs.some(one => one.name === name))
            keep(programs.map(one => one.name === name ? {
                    name,
                    how
                } : one));
        else
            keep([...programs, {
                    name,
                    how
                }]);
    }

    function forget(name: string): void {
        fresh();
        keep(programs.filter(one => one.name !== name));
    }

    // The other program may have written since, and a write must never undo that.
    function fresh(): void {
        file.reload();
        file.waitForJob();
        take(file.text());
    }

    function keep(all: var): void {
        programs = all;
        file.setText(JSON.stringify({
            programs
        }) + "\n");
    }

    // For a window that opened before there was a file to watch.
    function refresh(): void {
        file.reload();
    }

    function take(text: string): void {
        try {
            programs = JSON.parse(text).programs.filter(one => typeof one.name === "string" && ["show", "quiet", "none"].includes(one.how)).map(one => ({
                        name: one.name,
                        how: one.how
                    }));
        } catch (error) {
            // Nothing chosen yet, or half written: what was true stays.
        }
    }

    // The first message after a start must find the choices, not an empty list.
    Component.onCompleted: take(file.text())

    FileView {
        id: file

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/wisos-messages.json`
        blockLoading: true
        blockWrites: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: senders.take(text())
    }
}
