//@ pragma UseQApplication
// Classic WisOs in the "Waterline" design. Runs in Quickshell on top of KWin.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: shell

    // The line of the screen that was used last, for the keyboard.
    property var lines: []
    readonly property var openLine: lines.find(one => one.open !== "") ?? null

    Variants {
        // KDE's desktop draws its own. "wisos-shell --alone" says that it does not run.
        model: Quickshell.env("WISOS_ALONE") ? Quickshell.screens : []

        Wallpaper {
            required property var modelData
            screen: modelData
        }
    }

    // Above the line's own window a click must close it, too. They do not overlap.
    Variants {
        model: shell.openLine ? Quickshell.screens : []

        PanelWindow {
            required property var modelData

            screen: modelData
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            margins.bottom: modelData === shell.openLine?.screen ? shell.openLine.height : Theme.line
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "wisos-beside"
            WlrLayershell.layer: WlrLayer.Top

            MouseArea {
                anchors.fill: parent
                onClicked: shell.openLine.open = ""
            }
        }
    }

    Variants {
        model: Quickshell.screens

        Line {
            id: line

            required property var modelData

            screen: modelData
            Component.onCompleted: shell.lines = [...shell.lines, line]
            Component.onDestruction: shell.lines = shell.lines.filter(one => one !== line)
        }
    }

    IpcHandler {
        target: "line"

        // Not "show": quickshell's own command would take that word.
        function rise(what: string): void {
            if (["programs", "happens", "controls", "wallpaper"].includes(what))
                shell.lines[0]?.show(what);
        }

        function state(): string {
            return shell.openLine?.open ?? "";
        }

        function titles(): string {
            return shell.openLine?.titles ?? "";
        }
    }

    IpcHandler {
        target: "notices"

        function count(): int {
            return Notices.all.length;
        }

        function quiet(on: bool): void {
            Notices.quiet = on;
        }

        function clear(): void {
            Notices.clear();
        }
    }
}
