// The menus of the program in front, for the menu bar.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: menus

    readonly property var front: Windows.front
    // File, Edit and so on; and what is in the one that is open.
    property var titles: []
    property var page: []
    property var asked: null

    function tell(what: string, id: int): void {
        // Asked from the window itself: a property made from it can still be the old one here.
        if (reader.running && front?.service && front?.path)
            reader.write(JSON.stringify({
                [what]: [front.service, front.path, id]
            }) + "\n");
    }

    function read(id: int): void {
        page = [];
        asked = id;
        tell("read", id);
    }

    function use(id: int): void {
        tell("use", id);
    }

    onFrontChanged: {
        titles = [];
        page = [];
        tell("read", 0);
    }

    Process {
        id: reader

        command: ["/usr/lib/wisos/shell-menu"]
        running: Desk.bar
        stdinEnabled: true
        onStarted: menus.tell("read", 0)
        stdout: SplitParser {
            onRead: line => {
                try {
                    const one = JSON.parse(line);
                    // An answer for a program that is no longer in front comes too late.
                    if (one.service !== menus.front?.service || one.path !== menus.front?.path)
                        return;
                    if (one.id === 0)
                        menus.titles = one.entries.filter(entry => !entry.line && entry.text);
                    else if (one.id === menus.asked)
                        menus.page = one.entries;
                } catch (error) {
                    // Not for us.
                }
            }
        }
    }
}
