// What every design of ours has: the picture, closing with a click beside, and
// the commands for the keyboard and the tests. "line" is the design's own window.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: shell

    required property Component line
    required property Component picture

    // The line of the screen that was used last, for the keyboard.
    property var lines: []
    readonly property var openLine: lines.find(one => one.open !== "") ?? null

    Variants {
        // KDE's desktop draws its own. "wisos-shell --alone" says that it does not run.
        model: Quickshell.env("WISOS_ALONE") ? Quickshell.screens : []

        delegate: shell.picture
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

        delegate: shell.line
    }

    function add(one): void {
        lines = [...lines, one];
    }

    function remove(one): void {
        lines = lines.filter(other => other !== one);
    }

    IpcHandler {
        target: "line"

        // Not "show": quickshell's own command would take that word.
        function rise(what: string): void {
            if (["programs", "happens", "controls", "wallpaper", "clipboard", "widgets", "networks", "power", "focus", "still", ...Quick.panels].includes(what))
                shell.lines[0]?.show(what);
        }

        function menu(index: int): void {
            shell.lines[0]?.menu(index);
        }

        function choices(): string {
            return shell.openLine?.choices ?? "";
        }

        function state(): string {
            return shell.openLine?.open ?? "";
        }

        function titles(): string {
            return shell.openLine?.titles ?? "";
        }
    }

    IpcHandler {
        target: "windows"

        function shown(): int {
            return Windows.shown().length;
        }

        function away(): void {
            Windows.putAway();
        }

        function back(): void {
            Windows.bringBack();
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

        function focus(minutes: int): void {
            Notices.focus(Date.now() + minutes * 60000);
        }

        function clear(): void {
            Notices.clear();
        }
    }
}
