import QtQuick
import "file:///usr/share/wisos/start"

// Sign-in screen of WisOs. "sddm", "userModel", "sessionModel" and "keyboard" come
// from SDDM, which also checks the password: this is only the face of it.
Water {
    id: root

    property int user: Math.max(0, userModel.lastIndex)
    property int session: Math.max(0, sessionModel.lastIndex)
    // Somebody whose name is not in the list, for example from a network.
    property bool other: userModel.count === 0
    property string trouble: ""
    property bool busy: false

    function enter(): void {
        const name = other ? nameField.text : people.itemAt(user)?.name ?? "";
        if (!name || busy)
            return;
        trouble = "";
        busy = true;
        sddm.login(name, field.text, session);
    }

    width: 1280
    height: 800
    asking: true
    line: Math.floor(height / 2 - 20)
    Component.onCompleted: field.forceActiveFocus()

    Connections {
        function onLoginFailed(): void {
            root.busy = false;
            root.trouble = qsTr("Wrong password. Please try again.");
            field.empty();
            field.forceActiveFocus();
        }

        target: sddm
    }

    WaterClock {
        line: root.line
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.line + 30
        spacing: 14

        Flow {
            anchors.horizontalCenter: parent.horizontalCenter
            // Counted, because a Flow only knows how wide it is, not how wide it could be.
            width: {
                let needs = 0;
                for (let i = 0; i < people.count; i++)
                    needs += (people.itemAt(i)?.width ?? 0) + spacing;
                return Math.min(needs, root.width - 80);
            }
            spacing: 6

            Repeater {
                id: people

                model: userModel

                WaterKey {
                    required property int index
                    required property string name
                    required property string realName

                    text: realName || name
                    // One person alone needs no button, only the name.
                    chosen: userModel.count > 1 && !root.other && root.user === index
                    onUsed: {
                        root.other = false;
                        root.user = index;
                        root.trouble = "";
                        field.empty();
                        field.forceActiveFocus();
                    }
                }
            }
        }

        WaterField {
            id: nameField

            visible: root.other
            anchors.horizontalCenter: parent.horizontalCenter
            hint: qsTr("User name")
            onSent: field.forceActiveFocus()
        }

        WaterField {
            id: field

            anchors.horizontalCenter: parent.horizontalCenter
            hint: qsTr("Password")
            secret: TextInput.Password
            onSent: root.enter()
        }

        WaterWords {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 22
            text: root.busy ? qsTr("Opening…") : root.trouble || (keyboard.capsLock ? qsTr("Caps Lock is on") : "")
            color: root.trouble ? "#ffc061" : "#9dbdb7"
        }

        WaterKey {
            anchors.horizontalCenter: parent.horizontalCenter
            text: qsTr("Sign in")
            chosen: true
            onUsed: root.enter()
        }
    }

    Row {
        x: 24
        y: parent.height - height - 20
        spacing: 6

        // A wrong keyboard layout is the usual reason for a "wrong" password.
        WaterKey {
            visible: keyboard.layouts.length > 1
            text: qsTr("Keyboard: %1").arg(keyboard.layouts[keyboard.currentLayout]?.longName ?? "")
            onUsed: keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length
        }

        WaterKey {
            visible: sessions.count > 1
            text: sessions.itemAt(root.session)?.name ?? ""
            onUsed: root.session = (root.session + 1) % sessions.count
        }

        WaterKey {
            visible: !root.other
            text: qsTr("Somebody else")
            onUsed: {
                root.other = true;
                nameField.forceActiveFocus();
            }
        }
    }

    // Only to read the names of the sessions.
    Repeater {
        id: sessions

        model: sessionModel

        Item {
            required property string name
        }
    }

    Row {
        x: parent.width - width - 24
        y: parent.height - height - 20
        spacing: 6

        WaterKey {
            visible: sddm.canSuspend
            text: qsTr("Sleep")
            onUsed: sddm.suspend()
        }

        WaterKey {
            visible: sddm.canReboot
            text: qsTr("Restart")
            onUsed: sddm.reboot()
        }

        WaterKey {
            visible: sddm.canPowerOff
            text: qsTr("Turn off")
            onUsed: sddm.powerOff()
        }
    }
}
