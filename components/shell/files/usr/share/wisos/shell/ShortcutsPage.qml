import QtQuick
import Quickshell
import Quickshell.Wayland
import "combos.js" as Rule

// Settings, Keyboard: the key combinations. A click, then the new keys.
Column {
    id: page

    property string trouble: ""

    spacing: 4
    Component.onCompleted: Shortcuts.refresh()
    Component.onDestruction: Shortcuts.waits = ""

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
    }

    Words {
        width: page.width
        topPadding: 16
        text: qsTr("Key combinations")
        font.pixelSize: 17
        font.bold: true
    }

    Note {
        text: qsTr("Click one and press the new keys. Esc leaves it as it is, Backspace takes it away.")
    }

    // While somebody presses new keys, the old ones must not do their work.
    ShortcutInhibitor {
        window: page.QsWindow.window
        enabled: Shortcuts.waits !== ""
    }

    Repeater {
        model: ScriptModel {
            objectProp: "name"
            values: Shortcuts.all
        }

        Column {
            id: one

            required property var modelData
            readonly property string id: modelData.part + "/" + modelData.what
            readonly property bool waiting: Shortcuts.waits === id
            readonly property var conflict: Shortcuts.conflict?.part === modelData.part && Shortcuts.conflict?.what === modelData.what ? Shortcuts.conflict : null

            width: page.width

            Item {
                width: parent.width
                height: 44

                Words {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - side.width - 12
                    text: one.modelData.name
                    font.pixelSize: 15
                }

                Row {
                    id: side

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    TextKey {
                        visible: !one.modelData.usual && !one.waiting
                        text: qsTr("As before")
                        onUsed: Shortcuts.reset(one.modelData.part, one.modelData.what)
                    }

                    TextKey {
                        id: key

                        text: one.waiting ? qsTr("Press the keys…") : one.modelData.keys.map(Shortcuts.plain).join(qsTr(" or ")) || qsTr("None")
                        chosen: one.waiting
                        Accessible.name: `${one.modelData.name}: ${text}`
                        onActiveFocusChanged: if (!activeFocus && one.waiting)
                            Shortcuts.waits = ""
                        readonly property bool waiting: one.waiting
                        onWaitingChanged: if (waiting)
                            forceActiveFocus()
                        onUsed: {
                            page.trouble = "";
                            Shortcuts.waits = one.waiting ? "" : one.id;
                        }
                        Keys.priority: Keys.BeforeItem
                        Keys.onPressed: event => {
                            if (!one.waiting)
                                return;
                            event.accepted = true;
                            const bare = !(event.modifiers & ~Qt.KeypadModifier);
                            if (bare && event.key === Qt.Key_Escape) {
                                Shortcuts.waits = "";
                                return;
                            }
                            const wanted = bare && event.key === Qt.Key_Backspace ? 0 : Rule.combo(event.key, event.modifiers);
                            if (wanted === 0 && event.key !== Qt.Key_Backspace)
                                return;
                            page.trouble = wanted === -1 ? one.id : "";
                            if (wanted === -1)
                                return;
                            Shortcuts.waits = "";
                            Shortcuts.set(one.modelData.part, one.modelData.what, wanted);
                        }
                    }
                }
            }

            Note {
                visible: page.trouble === one.id
                text: qsTr("Programs need this one themselves. Take one with the Windows key.")
                color: Theme.sun
            }

            Row {
                visible: one.conflict !== null
                spacing: 8

                Words {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("%1 already belongs to: %2").arg(one.conflict?.keys ?? "").arg(one.conflict?.owner ?? "")
                    textFormat: Text.PlainText
                    color: Theme.sun
                }

                TextKey {
                    text: qsTr("Use it here")
                    onUsed: Shortcuts.setAnyway()
                }
            }
        }
    }
}
