//@ pragma UseQApplication
//@ pragma AppId wisos-shot
// Wis Screenshot: the screen stands still. Draw the part you want, or take all of it.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    PanelWindow {
        id: window

        // The chosen part, in points of this window. Empty: everything.
        property rect part: Qt.rect(0, 0, 0, 0)
        readonly property bool some: part.width > 4 && part.height > 4
        readonly property rect shown: some ? part : Qt.rect(picture.x, picture.y, picture.width, picture.height)
        // Points of the picture for each point on the screen.
        readonly property real finer: picture.width ? whole.implicitWidth / picture.width : 1

        function take(what: string): void {
            const size = Qt.size(Math.round(shown.width * finer), Math.round(shown.height * finer));
            piece.grabToImage(result => Shots.use(result, what), size);
        }

        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true
        exclusionMode: ExclusionMode.Ignore
        color: Shots.window ? "#e6101828" : "black"
        WlrLayershell.namespace: "wisos-shot"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Connections {
            target: Shots

            function onDone(): void {
                Qt.quit();
            }
        }

        Item {
            id: picture

            // A window is smaller than the screen and stands in the middle.
            readonly property real fits: Math.min(1, window.width / Math.max(1, whole.implicitWidth / window.screen.devicePixelRatio), (window.height - 160) / Math.max(1, whole.implicitHeight / window.screen.devicePixelRatio))

            width: Shots.window ? whole.implicitWidth / window.screen.devicePixelRatio * fits : window.width
            height: Shots.window ? whole.implicitHeight / window.screen.devicePixelRatio * fits : window.height
            x: Math.round((window.width - width) / 2)
            y: Shots.window ? Math.max(20, Math.round((window.height - 120 - height) / 2)) : 0

            Image {
                id: whole

                anchors.fill: parent
                source: Shots.taken ? "file://" + encodeURI(Shots.taken) : ""
                cache: false
            }
        }

        // What is not chosen gets darker; the chosen part is drawn again above it.
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: window.some ? 0.55 : 0
        }

        Item {
            id: piece

            x: window.shown.x
            y: window.shown.y
            width: window.shown.width
            height: window.shown.height
            clip: true

            Image {
                x: picture.x - piece.x
                y: picture.y - piece.y
                width: picture.width
                height: picture.height
                source: whole.source
                cache: false
            }
        }

        Rectangle {
            visible: window.some
            x: piece.x - 2
            y: piece.y - 2
            width: piece.width + 4
            height: piece.height + 4
            color: "transparent"
            border.color: Theme.accent
            border.width: 2
        }

        MouseArea {
            property point from

            anchors.fill: parent
            focus: true
            cursorShape: Qt.CrossCursor
            onPressed: mouse => {
                from = Qt.point(mouse.x, mouse.y);
                window.part = Qt.rect(0, 0, 0, 0);
            }
            onPositionChanged: mouse => {
                const inside = (at, low, size) => Math.round(Math.max(low, Math.min(low + size, at)));
                const left = inside(Math.min(from.x, mouse.x), picture.x, picture.width);
                const top = inside(Math.min(from.y, mouse.y), picture.y, picture.height);
                window.part = Qt.rect(left, top, inside(Math.max(from.x, mouse.x), picture.x, picture.width) - left, inside(Math.max(from.y, mouse.y), picture.y, picture.height) - top);
            }
            Keys.onEscapePressed: Qt.quit()
            Keys.onReturnPressed: window.take("copy")
            Keys.onEnterPressed: window.take("copy")
            Keys.onPressed: event => {
                if (event.modifiers & Qt.ControlModifier && (event.key === Qt.Key_C || event.key === Qt.Key_S)) {
                    window.take(event.key === Qt.Key_C ? "copy" : "save");
                    event.accepted = true;
                }
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            // It makes room when the chosen part reaches down to it.
            y: window.some && window.part.y + window.part.height > window.height - 110 && window.part.y > 110 ? 28 : window.height - height - 28
            width: keys.width + 24
            height: 78
            radius: 24
            color: Theme.water
            border.color: Theme.edge

            // A click on the bar itself draws nothing.
            MouseArea {
                anchors.fill: parent
            }

            Words {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 9
                text: Shots.trouble || (window.some ? `${Math.round(window.part.width * window.finer)} × ${Math.round(window.part.height * window.finer)}` : Shots.window ? qsTr("The window in front") : qsTr("Draw a part, or take the whole screen"))
                color: Shots.trouble ? Theme.sun : Theme.soft
                font.pixelSize: 13
            }

            Row {
                id: keys

                x: 12
                y: 32
                spacing: 4

                TextKey {
                    text: qsTr("Copy")
                    chosen: true
                    onUsed: window.take("copy")
                }

                TextKey {
                    text: qsTr("Save")
                    onUsed: window.take("save")
                }

                TextKey {
                    text: qsTr("Change it")
                    onUsed: window.take("change")
                }

                TextKey {
                    text: qsTr("Leave")
                    onUsed: Qt.quit()
                }
            }
        }

        IpcHandler {
            target: "program"

            function choose(x: int, y: int, width: int, height: int): void {
                window.part = Qt.rect(x, y, width, height);
            }

            function take(what: string): void {
                window.take(what);
            }

            function state(): string {
                return `${whole.implicitWidth}x${whole.implicitHeight} ${Shots.trouble || "good"}`;
            }
        }
    }
}
