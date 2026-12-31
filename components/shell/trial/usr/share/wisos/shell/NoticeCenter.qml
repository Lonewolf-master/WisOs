import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: center

    visible: false
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "wisos-notice-center"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    MouseArea {
        anchors.fill: parent
        focus: true
        onClicked: center.visible = false
        Keys.onEscapePressed: center.visible = false
    }

    Rectangle {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 40
        anchors.rightMargin: 10
        width: 372
        height: Math.min(parent.height - 140, 76 + Math.max(60, list.contentHeight))
        radius: Theme.radius
        color: Theme.dark ? "#f0141821" : "#f0e6eaf2"
        border.color: Theme.edge
        border.width: 1

        // Clicks beside a message do not close it.
        MouseArea {
            anchors.fill: parent
        }

        Row {
            x: 16
            y: 14
            spacing: 10

            IslandButton {
                width: 200
                text: Notices.quiet ? qsTr("Do Not Disturb: on") : qsTr("Do Not Disturb: off")
                onUsed: Notices.quiet = !Notices.quiet
            }

            IslandButton {
                width: 130
                text: qsTr("Clear all")
                enabled: Notices.all.length > 0
                onUsed: Notices.clear()
            }
        }

        Text {
            visible: Notices.all.length === 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: 78
            text: qsTr("No messages")
            color: Theme.text
            font.pixelSize: 13
        }

        ListView {
            id: list

            anchors.fill: parent
            anchors.margins: 16
            anchors.topMargin: 60
            spacing: 8
            clip: true
            model: ScriptModel {
                values: Notices.all
            }

            delegate: NoticeCard {
                required property var modelData

                notice: modelData
            }
        }
    }

    IpcHandler {
        target: "notices"

        function toggle(): void {
            center.visible = !center.visible;
        }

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
