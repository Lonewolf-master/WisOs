//@ pragma UseQApplication
//@ pragma AppId wisos-files
// Files of WisOs: our windows on top of KDE's engine for files.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    function open(url: string): void {
        windows.append({
            url
        });
    }

    // The folder of a file, with the file chosen in it.
    function reveal(url: string): void {
        open(url.replace(/\/[^/]*\/?$/, "") || "file:///");
        all.objectAt(windows.count - 1).wanted = decodeURIComponent(url.replace(/\/$/, "").split("/").pop());
    }

    Component.onCompleted: Quickshell.env("WISOS_SHOW") ? reveal(Quickshell.env("WISOS_SHOW")) : open(Quickshell.env("WISOS_FOLDER") || "")

    ListModel {
        id: windows
    }

    Instantiator {
        id: all

        model: windows

        delegate: FilesWindow {
            required property int index
            required property string url

            first: url
            onGone: root.close(index)
        }
    }

    function close(index: int): void {
        windows.remove(index);
        if (windows.count === 0)
            Qt.quit();
    }

    IpcHandler {
        target: "files"

        function open(url: string): void {
            root.open(url);
        }

        function reveal(url: string): void {
            root.reveal(url);
        }

        function go(url: string): void {
            all.objectAt(0).go(url);
        }

        // Not "show": the command line of Quickshell keeps that word for itself.
        function display(view: string): void {
            all.objectAt(0).show(view);
        }

        function enter(name: string): void {
            const view = all.objectAt(0).active;
            for (let row = 0; row < view.count; row++) {
                if (view.modelAt(row).display === name)
                    view.openRow(row);
            }
        }

        function choose(name: string): void {
            const view = all.objectAt(0).active;
            for (let row = 0; row < view.count; row++) {
                if (view.modelAt(row).display === name)
                    view.select(row, 0);
            }
        }

        function act(what: string): void {
            const view = all.objectAt(0).active;
            const acts = ({
                    copy: () => view.copy(),
                    cut: () => view.cut(),
                    paste: () => view.paste(),
                    bin: () => view.act("trash")
                });
            const act = acts[what];
            if (act)
                act();
        }

        function peek(): void {
            all.objectAt(0).peek();
        }

        function details(): void {
            Places.details = true;
            Places.look(all.objectAt(0).lookedUrl);
        }

        function state(): string {
            const window = all.objectAt(0);
            return [window.url, window.view, window.active.count, window.active.chosen, window.peeking ? "peek" : "-", window.active.error || "good"].join(" ");
        }
    }
}
