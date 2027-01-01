import QtQuick
import Quickshell
import Quickshell.Wayland
import "combos.js" as Rule

// Which key is held to speak. For both designs.
Column {
    id: page

    property bool waiting: false
    property bool typed: false

    spacing: 8
    Component.onCompleted: Speech.refused = ""

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
    }

    Note {
        text: qsTr("Hold this key for 5 seconds, speak, and let go.")
    }

    // While somebody presses the new key, it must not do its old work.
    ShortcutInhibitor {
        window: page.QsWindow.window
        enabled: page.waiting
    }

    Row {
        spacing: 4

        Repeater {
            model: ["ctrl", "alt", "shift"]

            TextKey {
                required property string modelData

                text: Speech.names[modelData]
                chosen: !page.waiting && Desk.speechKey === modelData
                onUsed: {
                    page.waiting = false;
                    Speech.choose(modelData);
                }
            }
        }

        TextKey {
            id: other

            text: page.waiting ? qsTr("Press the key…") : typeof Desk.speechKey === "number" ? Speech.keyName : qsTr("Another key")
            chosen: page.waiting || typeof Desk.speechKey === "number"
            onActiveFocusChanged: if (!activeFocus)
                page.waiting = false
            onUsed: {
                page.typed = false;
                Speech.refused = "";
                page.waiting = !page.waiting;
                if (page.waiting)
                    forceActiveFocus();
            }
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => {
                if (!page.waiting)
                    return;
                event.accepted = true;
                const bare = !(event.modifiers & ~Qt.KeypadModifier);
                if (bare && event.key === Qt.Key_Escape) {
                    page.waiting = false;
                    return;
                }
                const wanted = Rule.speaker(event.key, event.modifiers);
                page.typed = wanted === -1;
                if (wanted <= 0)
                    return;
                page.waiting = false;
                Speech.choose(wanted);
            }
        }
    }

    Note {
        visible: page.typed
        text: qsTr("You need this key for typing. Take one such as F9 or Pause, or a combination with the Windows key.")
        color: Theme.sun
    }

    Note {
        visible: text
        text: Speech.refused
        color: Theme.sun
    }

    Note {
        visible: typeof Desk.speechKey === "number"
        text: qsTr("Programs do not get this key while it is chosen here.")
    }

    TextKey {
        visible: Desk.speechKey !== "ctrl"
        text: qsTr("As before: Ctrl")
        onUsed: Speech.choose("ctrl")
    }
}
