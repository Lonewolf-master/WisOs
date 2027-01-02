// What every design of ours has: the picture, closing with a click beside, and
// the commands for the keyboard and the tests. "line" is the design's own window.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "island.js" as Islands

Scope {
    id: shell

    required property Component line
    required property Component picture

    // The line of the screen that was used last, for the keyboard.
    property var lines: []
    readonly property var openLine: lines.find(one => one.open !== "") ?? null

    // Only the desktop itself does this, not each of our windows.
    Component.onCompleted: Light.follow()

    Connections {
        target: Theme

        function onSunUpChanged(): void {
            Light.follow();
        }

        function onChosenChanged(): void {
            Light.follow();
        }
    }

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

    Variants {
        id: bars

        model: Desk.bar ? Quickshell.screens : []

        MenuBar {
            required property var modelData

            screen: modelData
        }
    }

    Variants {
        model: Desk.stage ? Quickshell.screens.slice(0, 1) : []

        Stage {
            required property var modelData

            screen: modelData
        }
    }

    Variants {
        model: Desk.side ? Quickshell.screens.slice(0, 1) : []

        SideTab {
            required property var modelData

            screen: modelData
        }
    }

    // What was said is offered in the Island, which opens for it.
    Connections {
        target: Speech

        function onOffered(): void {
            if (shell.openLine?.open !== "happens")
                shell.lines[0]?.show("happens");
        }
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
            if (["programs", "happens", "controls", "wallpaper", "clipboard", "widgets", "networks", "power", "focus", "still", "system", ...Quick.panels].includes(what))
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

    // For the tests: the same functions the switches call.
    IpcHandler {
        target: "desk"

        function bar(on: bool): void {
            Desk.set("bar", on);
        }

        function stage(on: bool): void {
            Desk.set("stage", on);
        }

        function side(on: bool): void {
            Desk.set("side", on);
        }

        function shape(name: string): void {
            if (Islands.known(name))
                Desk.set("island", name);
        }

        function size(to: real): void {
            Desk.set("islandSize", to);
        }

        function island(): string {
            return shell.lines[0]?.measure ?? "";
        }

        function gauges(): string {
            return Gauges.shown.map(one => `${one.id} ${one.text}`).join(", ");
        }

        function gauge(id: string): void {
            Gauges.toggle(id);
        }

        function tidy(on: bool): void {
            Desk.set("tidy", on);
        }

        function add(): void {
            Desk.add();
        }

        function remove(): void {
            Desk.remove(Desk.desktops.length - 1);
        }

        function count(): int {
            return Desk.desktops.length;
        }

        function aside(): int {
            return Windows.aside.length;
        }

        function menus(): string {
            return Menus.titles.map(one => one.text).join(" ");
        }

        function front(): string {
            return JSON.stringify(Windows.front);
        }

        function open(what: string): void {
            const bar = bars.instances[0];
            const one = Menus.titles.find(one => one.text === what);
            bar?.drop(one ? String(one.id) : what, bar.contentItem);
        }

        function page(): string {
            return Menus.page.filter(one => !one.line).map(one => one.text).join("|");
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

        function showing(): int {
            return Notices.fresh.length;
        }

        function quiet(on: bool): void {
            Notices.quiet = on;
        }

        function isQuiet(): bool {
            return Notices.quiet;
        }

        function focus(minutes: int): void {
            Notices.focus(Date.now() + minutes * 60000);
        }

        function clear(): void {
            Notices.clear();
        }
    }
}
