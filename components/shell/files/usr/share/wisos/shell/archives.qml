//@ pragma UseQApplication
//@ pragma AppId wisos-archives
// Wis Archives: look into packed files and take out all of it or a part.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    FloatingWindow {
        id: window

        property var chosen: []

        function pick(path: string, more: bool): void {
            chosen = more ? chosen.includes(path) ? chosen.filter(one => one !== path) : [...chosen, path] : [path];
        }

        function enter(row: var): void {
            if (row.folder)
                Packed.inside = row.path;
        }

        function up(): void {
            Packed.inside = Packed.inside.includes("/") ? Packed.inside.replace(/\/[^/]*$/, "") : "";
        }

        title: Packed.file ? qsTr("%1 · Archives").arg(Packed.name) : qsTr("Archives")
        implicitWidth: 760
        implicitHeight: 560
        minimumSize: Qt.size(480, 360)
        color: Theme.water
        onVisibleChanged: if (!visible)
            Qt.quit()
        Component.onCompleted: {
            Packed.open(Quickshell.env("WISOS_FILE") || "");
            list.forceActiveFocus();
        }

        Connections {
            target: Packed

            function onInsideChanged(): void {
                window.chosen = [];
                list.currentIndex = 0;
            }

            function onLockedChanged(): void {
                word.text = "";
                if (Packed.locked)
                    word.input.forceActiveFocus();
            }
        }

        Shortcut {
            sequences: ["Ctrl+O"]
            onActivated: Packed.choose()
        }
        Shortcut {
            sequences: ["Ctrl+A"]
            onActivated: window.chosen = Packed.rows.map(one => one.path)
        }

        RoundKey {
            id: higher

            x: 12
            y: 12
            name: qsTr("The folder above")
            sign: "go-up"
            enabled: Packed.inside !== ""
            onUsed: window.up()
        }

        Words {
            anchors.left: higher.right
            anchors.leftMargin: 10
            anchors.right: other.left
            anchors.rightMargin: 10
            anchors.verticalCenter: higher.verticalCenter
            elide: Text.ElideMiddle
            font.pixelSize: 15
            text: Packed.file ? [Packed.name, ...Packed.inside.split("/")].filter(one => one).join(" › ") : ""
        }

        TextKey {
            id: other

            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: higher.verticalCenter
            text: qsTr("Open another")
            activeFocusOnTab: true
            Keys.onReturnPressed: used()
            onUsed: Packed.choose()
        }

        ListView {
            id: list

            anchors.top: higher.bottom
            anchors.topMargin: 8
            anchors.bottom: foot.top
            anchors.bottomMargin: 8
            x: 12
            width: parent.width - 24
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: Packed.rows
            activeFocusOnTab: true
            Accessible.role: Accessible.List
            Accessible.name: qsTr("What is inside")
            Keys.onReturnPressed: if (currentIndex >= 0 && Packed.rows[currentIndex])
                window.enter(Packed.rows[currentIndex])
            Keys.onSpacePressed: if (currentIndex >= 0 && Packed.rows[currentIndex])
                window.pick(Packed.rows[currentIndex].path, true)
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Backspace && Packed.inside) {
                    window.up();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Escape) {
                    window.chosen = [];
                    event.accepted = true;
                }
            }

            delegate: Rectangle {
                id: row

                required property var modelData
                required property int index
                readonly property bool on: window.chosen.includes(modelData.path)

                width: list.width
                height: 42
                radius: 10
                color: on ? Qt.alpha(Theme.accent, 0.28) : area.containsMouse ? Theme.dip : "transparent"
                border.width: list.activeFocus && list.currentIndex === index ? 2 : 0
                border.color: Theme.sun
                Accessible.role: Accessible.ListItem
                Accessible.name: modelData.name
                Accessible.selected: on
                Accessible.onPressAction: modelData.folder ? window.enter(modelData) : window.pick(modelData.path, true)

                Sign {
                    id: picture

                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    source: row.modelData.folder ? "folder" : "document-new"
                    color: Theme.text
                }

                Words {
                    anchors.left: picture.right
                    anchors.leftMargin: 12
                    anchors.right: size.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideMiddle
                    text: row.modelData.name
                }

                Words {
                    id: size

                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.soft
                    font.pixelSize: 13
                    text: Places.size(row.modelData.size)
                }

                MouseArea {
                    id: area

                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: mouse => {
                        list.currentIndex = row.index;
                        list.forceActiveFocus();
                        window.pick(row.modelData.path, (mouse.modifiers & Qt.ControlModifier) !== 0);
                    }
                    onDoubleClicked: window.enter(row.modelData)
                }
            }

            Words {
                anchors.centerIn: parent
                width: parent.width - 60
                visible: list.count === 0
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                color: Theme.soft
                text: Packed.reading ? qsTr("Looking inside…") : Packed.trouble || (Packed.file ? qsTr("Nothing is inside.") : qsTr("Open a packed file, such as a ZIP, to see what is inside."))
            }
        }

        Column {
            id: foot

            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            x: 12
            width: parent.width - 24
            spacing: 8

            Row {
                visible: Packed.locked
                width: parent.width
                spacing: 8

                Field {
                    id: word

                    width: parent.width - unlock.width - 8
                    hint: qsTr("This file has a password")
                    input.echoMode: TextInput.Password
                    input.inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                    onUsed: unlock.used()
                }

                TextKey {
                    id: unlock

                    text: qsTr("Unpack")
                    chosen: true
                    implicitHeight: 40
                    activeFocusOnTab: true
                    Keys.onReturnPressed: used()
                    onUsed: if (word.text)
                        Packed.again(word.text)
                }
            }

            Item {
                width: parent.width
                height: 40

                Words {
                    anchors.left: parent.left
                    anchors.right: keys.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    font.pixelSize: 13
                    color: Packed.trouble ? Theme.text : Theme.soft
                    text: Packed.busy ? qsTr("Unpacking…") : Packed.made ? qsTr("Unpacked as “%1”.").arg(Packed.made.replace(/^.*\//, "")) : list.count && Packed.trouble ? Packed.trouble : window.chosen.length ? qsTr("%n chosen", "", window.chosen.length) : Packed.cut ? qsTr("%1 things. The first 20,000 are shown; unpacking takes all.").arg(Packed.count) : Packed.count ? qsTr("%1 things, %2 when unpacked").arg(Packed.count).arg(Places.size(Packed.bytes)) : ""
                }

                Row {
                    id: keys

                    anchors.right: parent.right
                    spacing: 8

                    TextKey {
                        visible: Packed.made !== ""
                        text: qsTr("Show it")
                        implicitHeight: 40
                        activeFocusOnTab: true
                        Keys.onReturnPressed: used()
                        onUsed: Packed.show()
                    }

                    TextKey {
                        text: qsTr("Unpack to…")
                        enabled: Packed.count > 0 && !Packed.busy
                        implicitHeight: 40
                        activeFocusOnTab: true
                        Keys.onReturnPressed: used()
                        onUsed: Packed.takeTo(window.chosen)
                    }

                    TextKey {
                        text: window.chosen.length ? qsTr("Unpack these here") : qsTr("Unpack here")
                        enabled: Packed.count > 0 && !Packed.busy
                        chosen: true
                        implicitHeight: 40
                        activeFocusOnTab: true
                        Keys.onReturnPressed: used()
                        onUsed: Packed.take(Packed.folder, window.chosen, "")
                    }
                }
            }
        }

        IpcHandler {
            target: "program"

            function state(): string {
                return [Packed.name, Packed.inside || "-", Packed.rows.length, Packed.count, window.chosen.length, Packed.locked ? "locked" : Packed.trouble ? "trouble" : Packed.busy || Packed.reading ? "busy" : "good", Packed.made || "-"].join(" ");
            }

            function enter(path: string): void {
                Packed.inside = path;
            }

            function choose(path: string): void {
                window.pick(path, true);
            }

            function take(): void {
                Packed.take(Packed.folder, window.chosen, "");
            }
        }
    }
}
