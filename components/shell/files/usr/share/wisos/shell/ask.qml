//@ pragma UseQApplication
//@ pragma AppId wisos-ask
// One question of a WisOs program: a message, yes or no, a line to write, or a list.
import QtQuick
import Quickshell
import "ask.js" as Ask

ShellRoot {
    id: root

    readonly property var asked: Question.asked
    readonly property string kind: asked.kind
    readonly property bool writes: kind === "inputbox" || kind === "password"
    readonly property bool lists: kind === "menu" || kind === "checklist"
    readonly property bool tells: ["msgbox", "error", "sorry", "textbox"].includes(kind)
    readonly property bool warns: kind === "error" || kind === "sorry" || kind.startsWith("warning")
    property int row: Ask.first(asked)
    property var ticks: asked.rows.map(one => one.on)
    property bool over: false

    function end(code: int): void {
        if (over)
            return;
        over = true;
        Question.answer(code, code === 0 ? Ask.said(asked, row, ticks, line.text) : "");
    }

    function tick(at: int): void {
        ticks = ticks.map((one, i) => i === at ? !one : one);
    }

    FloatingWindow {
        id: window

        title: root.asked.title
        implicitWidth: root.kind === "textbox" ? 760 : 520
        implicitHeight: Math.min(680, all.implicitHeight + 48)
        minimumSize: Qt.size(360, 160)
        color: Theme.water
        onVisibleChanged: if (!visible)
            root.end(root.kind === "yesnocancel" ? 2 : 1)

        FocusScope {
            id: keys

            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.end(root.kind === "yesnocancel" ? 2 : 1)
            Keys.onReturnPressed: root.end(0)
            Keys.onEnterPressed: root.end(0)

            Column {
                id: all

                x: 24
                y: 24
                width: parent.width - 48
                spacing: 18

                Row {
                    width: parent.width
                    spacing: 14

                    // Something went wrong, or cannot be undone.
                    Rectangle {
                        id: mark

                        visible: root.warns
                        width: 34
                        height: 34
                        radius: 17
                        color: Theme.sun

                        Words {
                            anchors.centerIn: parent
                            text: "!"
                            color: "#2b1a00"
                            font.pixelSize: 20
                            font.bold: true
                        }
                    }

                    Flickable {
                        id: paperRoll

                        width: parent.width - (mark.visible ? 48 : 0)
                        height: Math.min(words.implicitHeight, root.lists ? 200 : 480)
                        contentHeight: words.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Words {
                            id: words

                            width: parent.width
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                            lineHeight: 1.2
                            font.pixelSize: 16
                            text: root.kind === "textbox" ? Question.paper : root.asked.text
                            Accessible.role: Accessible.StaticText
                            Accessible.name: text
                        }
                    }
                }

                Field {
                    id: line

                    visible: root.writes
                    width: parent.width
                    text: root.asked.start
                    input.echoMode: root.kind === "password" ? TextInput.Password : TextInput.Normal
                    hint: root.kind === "password" ? qsTr("Password") : ""
                    onUsed: root.end(0)
                }

                ListView {
                    id: list

                    visible: root.lists
                    width: parent.width
                    height: Math.min(contentHeight, 330)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.asked.rows
                    currentIndex: root.row
                    onCurrentIndexChanged: if (currentIndex >= 0)
                        root.row = currentIndex
                    activeFocusOnTab: true
                    // A letter goes to the next row that starts with it.
                    Keys.onPressed: event => {
                        const at = Ask.next(root.asked, root.row, event.text);
                        if (at < 0)
                            return;
                        currentIndex = at;
                        event.accepted = true;
                    }
                    Keys.onSpacePressed: root.kind === "checklist" ? root.tick(root.row) : root.end(0)

                    delegate: Rectangle {
                        id: one

                        required property var modelData
                        required property int index
                        readonly property bool on: root.kind === "checklist" ? root.ticks[index] === true : root.row === index

                        width: list.width
                        height: Math.max(44, name.implicitHeight + 20)
                        radius: 12
                        color: root.row === index || area.containsMouse ? Theme.dip : "transparent"
                        border.width: root.row === index && list.activeFocus ? 2 : 0
                        border.color: Theme.sun
                        Accessible.role: root.kind === "checklist" ? Accessible.CheckBox : Accessible.RadioButton
                        Accessible.name: modelData.text
                        Accessible.checked: on

                        Rectangle {
                            id: dot

                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: 20
                            height: 20
                            radius: root.kind === "checklist" ? 6 : 10
                            color: one.on ? Theme.accent : "transparent"
                            border.width: one.on ? 0 : 2
                            border.color: Theme.soft

                            Words {
                                visible: one.on
                                anchors.centerIn: parent
                                text: root.kind === "checklist" ? "✓" : "●"
                                color: Theme.water
                                font.pixelSize: root.kind === "checklist" ? 14 : 9
                            }
                        }

                        Words {
                            id: name

                            anchors.left: dot.right
                            anchors.leftMargin: 12
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            wrapMode: Text.Wrap
                            text: one.modelData.text
                            font.pixelSize: 15
                        }

                        MouseArea {
                            id: area

                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                root.row = one.index;
                                list.currentIndex = one.index;
                                list.forceActiveFocus();
                                if (root.kind === "checklist")
                                    root.tick(one.index);
                            }
                            onDoubleClicked: if (root.kind === "menu")
                                root.end(0)
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    spacing: 8

                    Repeater {
                        // Each: the words, and how it ends. The usual answer stands at the right.
                        model: {
                            const labels = root.asked.labels;
                            const cancel = [labels.cancel || qsTr("Cancel"), root.kind === "yesnocancel" ? 2 : 1];
                            const no = [labels.no || qsTr("No"), 1], yes = [labels.yes || qsTr("Yes"), 0];
                            if (root.tells)
                                return [[labels.ok || qsTr("OK"), 0]];
                            if (root.kind === "yesno" || root.kind === "warningyesno")
                                return [no, yes];
                            if (root.kind === "yesnocancel")
                                return [cancel, no, yes];
                            return [cancel, [root.kind === "warningcontinuecancel" ? labels.continue || qsTr("Continue") : labels.ok || qsTr("OK"), 0]];
                        }

                        TextKey {
                            id: key

                            required property var modelData

                            text: modelData[0]
                            chosen: modelData[1] === 0
                            implicitWidth: Math.max(96, text.length * 9 + 32)
                            implicitHeight: 40
                            activeFocusOnTab: true
                            border.width: activeFocus ? 2 : 0
                            border.color: Theme.sun
                            onUsed: root.end(modelData[1])
                            Keys.onReturnPressed: used()
                            Keys.onEnterPressed: used()
                            Keys.onSpacePressed: used()
                        }
                    }
                }
            }
        }
        Component.onCompleted: {
            if (root.writes) {
                line.input.forceActiveFocus();
                line.input.selectAll();
            } else if (root.lists) {
                list.positionViewAtIndex(root.row, ListView.Contain);
                list.forceActiveFocus();
            } else {
                keys.forceActiveFocus();
            }
        }
    }
}
