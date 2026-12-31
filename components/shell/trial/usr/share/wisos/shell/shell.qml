//@ pragma UseQApplication
// WisOs shell, first trial: the Dock. Runs in Quickshell on top of KWin.
import Quickshell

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

    ControlCenter {
        id: control
    }

    NoticeCenter {
        id: notices
    }

    Popups {}
}
