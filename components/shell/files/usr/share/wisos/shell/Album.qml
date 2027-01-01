// The pictures of a folder and the work on them, for every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: album

    readonly property string tool: "/usr/lib/wisos/shell-picture"
    property var all: []
    property int place: -1
    readonly property var one: all[place] ?? null
    property var about: null
    property string trouble: ""
    property string wanted: ""
    readonly property bool busy: changing.running

    signal changed

    function plain(address: string): string {
        return address.startsWith("file://") ? decodeURIComponent(address.slice(7)) : address;
    }

    function open(address: string): void {
        wanted = plain(address);
        listing.command = [tool, "list", wanted];
        listing.running = true;
    }

    function step(by: int): void {
        if (all.length)
            place = (place + by + all.length) % all.length;
    }

    function save(words: var): void {
        if (!one || changing.running || !words.length)
            return;
        changing.command = [tool, "copy", one.path, ...words];
        changing.running = true;
    }

    // KDE's engine moves it to the bin, so it can come back.
    function bin(): void {
        if (!one || binning.running)
            return;
        binning.command = ["kioclient", "move", one.url, "trash:/"];
        binning.running = true;
    }

    function folder(): void {
        if (one)
            Quickshell.execDetached(["wisos-files", one.path.replace(/\/[^/]*$/, "") || "/"]);
    }

    onOneChanged: {
        about = null;
        if (one && !asking.running)
            asking.begin();
    }

    Process {
        id: listing

        stdout: StdioCollector {
            onStreamFinished: {
                let found = [];
                try {
                    found = JSON.parse(text);
                } catch (error) {
                    // Said below.
                }
                album.all = found;
                album.trouble = found.length ? "" : qsTr("There is no picture here.");
                album.place = found.length ? Math.max(0, found.findIndex(one => one.path === album.wanted)) : -1;
            }
        }
    }

    Process {
        id: asking

        property string path: ""

        function begin(): void {
            path = album.one.path;
            command = [album.tool, "about", path];
            running = true;
        }

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (asking.path === album.one?.path)
                        album.about = JSON.parse(text);
                } catch (error) {
                    // Then nothing is said about it.
                }
            }
        }
        onExited: if (album.one && path !== album.one.path)
            begin()
    }

    Process {
        id: changing

        stdout: StdioCollector {
            id: made
        }
        onExited: code => {
            if (code !== 0) {
                album.trouble = qsTr("Not saved. Is there room, and may you write in this folder? The picture itself was not touched.");
                return;
            }
            album.changed();
            album.open(JSON.parse(made.text).path);
        }
    }

    Process {
        id: binning

        onExited: code => {
            if (code !== 0) {
                album.trouble = qsTr("This picture could not go to the bin.");
                return;
            }
            const next = album.all[album.place + 1] ?? album.all[album.place - 1];
            if (next) {
                album.open(next.path);
            } else {
                album.all = [];
                album.place = -1;
                album.trouble = qsTr("There is no picture here.");
            }
        }
    }
}
