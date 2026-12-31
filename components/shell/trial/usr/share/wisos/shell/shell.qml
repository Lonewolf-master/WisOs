// WisOs shell, first trial: the Dock. Runs in Quickshell on top of KWin.
import Quickshell

ShellRoot {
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
}
