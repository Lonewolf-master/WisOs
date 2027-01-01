//@ pragma UseQApplication
// WisOs shell, first trial: the Dock. Runs in Quickshell on top of KWin.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    Variants {
        // KDE's desktop draws its own. "wisos-shell --alone" says that it does not run.
        model: Quickshell.env("WISOS_ALONE") ? Quickshell.screens : []

        Wallpaper {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        Dock {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        MenuBar {
            required property var modelData
            screen: modelData
            onMarkClicked: apps.visible = !apps.visible
            onSearchClicked: search.toggle()
            onStateClicked: control.visible = !control.visible
            onNoticesClicked: notices.visible = !notices.visible
        }
    }

    Variants {
        model: Quickshell.screens

        Island {
            required property var modelData
            screen: modelData
        }
    }

    // One for all screens; it opens on the screen in use.
    AppsMenu {
        id: apps
    }

    LazyLoader {
        id: search

        function toggle(): void {
            const wasOpen = active && item.visible;
            unload.stop();
            active = false;
            active = !wasOpen;
        }

        Search {
            // KDE may still be opening what was chosen, so the search goes a little later.
            onClosed: {
                visible = false;
                unload.restart();
            }
        }
    }

    Timer {
        id: unload

        interval: 5000
        onTriggered: search.active = false
    }

    IpcHandler {
        target: "search"

        function toggle(): void {
            search.toggle();
        }

        function titles(): string {
            return search.item?.titles ?? "";
        }
    }

    ControlCenter {
        id: control
    }

    NoticeCenter {
        id: notices
    }

    Popups {}
}
