import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import org.kde.kirigami as Kirigami

PanelWindow {
    id: menu

    readonly property int cell: 112
    readonly property var programs: [...DesktopEntries.applications.values].filter(one => !one.noDisplay).sort((a, b) => a.name.localeCompare(b.name))
    readonly property var found: {
        const words = field.text.trim().toLowerCase();
        if (!words)
            return programs;
        const rank = one => {
            const name = one.name.toLowerCase();
            if (name.startsWith(words))
                return 0;
            if (name.includes(words))
                return 1;
            return [one.genericName, one.comment, ...one.keywords].some(text => (text ?? "").toLowerCase().includes(words)) ? 2 : 3;
        };
        return programs.map(one => ({
                    one: one,
                    rank: rank(one)
                })).filter(both => both.rank < 3).sort((a, b) => a.rank - b.rank).map(both => both.one);
    }

    function start(program): void {
        if (!program)
            return;
        // KDE starts it on its own, so it does not end together with the shell.
        Quickshell.execDetached(["kstart", "--application", program.id]);
        visible = false;
    }

    visible: false
    onVisibleChanged: if (visible) {
        field.text = "";
        grid.currentIndex = 0;
        field.forceActiveFocus();
    }

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "wisos-apps"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    // A click outside closes it.
    MouseArea {
        anchors.fill: parent
        onClicked: menu.visible = false
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(6 * menu.cell + 40, parent.width - 40)
        height: Math.min(560, parent.height - 120)
        radius: Theme.radius
        color: Theme.dark ? "#f0141821" : "#f0f4f6fb"
        border.color: Theme.edge
        border.width: 1

        // Clicks beside an icon do not close it.
        MouseArea {
            anchors.fill: parent
        }

        Rectangle {
            id: search

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 20
            height: 40
            radius: 20
            color: Theme.dark ? "#262b36" : "white"
            border.color: Theme.accent
            border.width: 1

            TextInput {
                id: field

                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text
                font.pixelSize: 15
                focus: true
                clip: true
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Search programs")
                onTextChanged: grid.currentIndex = 0
                onAccepted: menu.start(menu.found[grid.currentIndex])
                Keys.onEscapePressed: menu.visible = false
                Keys.onDownPressed: grid.moveCurrentIndexDown()
                Keys.onUpPressed: grid.moveCurrentIndexUp()
                Keys.onLeftPressed: grid.moveCurrentIndexLeft()
                Keys.onRightPressed: grid.moveCurrentIndexRight()

                Text {
                    visible: !field.text
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Search programs")
                    color: Theme.text
                    opacity: 0.5
                    font: field.font
                }
            }
        }

        Text {
            visible: menu.found.length === 0
            anchors.centerIn: parent
            text: qsTr("Nothing found")
            color: Theme.text
            font.pixelSize: 15
        }

        GridView {
            id: grid

            anchors.top: search.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 20
            cellWidth: menu.cell
            cellHeight: menu.cell
            clip: true
            model: menu.found
            highlightMoveDuration: Theme.quick
            highlight: Rectangle {
                radius: 14
                color: Theme.accent
                opacity: 0.25
            }

            delegate: Item {
                id: program

                required property int index
                required property var modelData

                width: menu.cell
                height: menu.cell
                Accessible.role: Accessible.Button
                Accessible.name: modelData.name
                Accessible.onPressAction: menu.start(modelData)

                Kirigami.Icon {
                    id: picture

                    anchors.top: parent.top
                    anchors.topMargin: 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 48
                    height: 48
                    source: program.modelData.icon || "application-x-executable"
                }

                Text {
                    anchors.top: picture.bottom
                    anchors.topMargin: 6
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 10
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    text: program.modelData.name
                    color: Theme.text
                    font.pixelSize: 12
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: grid.currentIndex = program.index
                    onClicked: menu.start(program.modelData)
                }
            }
        }
    }

    IpcHandler {
        target: "apps"

        function toggle(): void {
            menu.visible = !menu.visible;
        }
    }
}
