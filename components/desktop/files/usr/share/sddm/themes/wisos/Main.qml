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

    component Words: Text {
        color: "#eaf2ec"
        font.family: "Atkinson Hyperlegible"
        font.pixelSize: 16
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Key: Rectangle {
        id: key

        property alias text: words.text
        property bool chosen: false
        signal used

        width: words.implicitWidth + 28
        height: 38
        radius: 19
        color: chosen ? "#3fb8a6" : area.containsMouse || activeFocus ? "#17444b" : "transparent"
        border.color: activeFocus ? "#ffc061" : "transparent"
        border.width: 2
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.onPressAction: used()
        Keys.onReturnPressed: used()
        Keys.onEnterPressed: used()
        Keys.onSpacePressed: used()

        Words {
            id: words

            anchors.centerIn: parent
            color: key.chosen ? "#061c22" : "#eaf2ec"
        }

        MouseArea {
            id: area

            anchors.fill: parent
            hoverEnabled: true
            onClicked: key.used()
        }
    }

    component Field: Rectangle {
        property alias text: input.text
        property alias hint: hint.text
        property alias secret: input.echoMode
        signal sent

        function forceActiveFocus(): void {
            input.forceActiveFocus();
        }

        function empty(): void {
            input.text = "";
        }

        width: 360
        height: 48
        radius: 14
        color: "#eb061c22"
        border.color: input.activeFocus ? "#3fb8a6" : "#2a5960"
        border.width: 2

        TextInput {
            id: input

            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            verticalAlignment: TextInput.AlignVCenter
            activeFocusOnTab: true
            clip: true
            color: "#eaf2ec"
            selectionColor: "#3fb8a6"
            font.family: "Atkinson Hyperlegible"
            font.pixelSize: 18
            Accessible.role: Accessible.EditableText
            Accessible.name: hint.text
            Accessible.passwordEdit: echoMode === TextInput.Password
            onAccepted: parent.sent()

            Words {
                id: hint

                visible: !input.text
                anchors.verticalCenter: parent.verticalCenter
                color: "#9dbdb7"
            }
        }
    }

    Connections {
        function onLoginFailed(): void {
            root.busy = false;
            root.trouble = qsTr("Wrong password. Please try again.");
            field.empty();
            field.forceActiveFocus();
        }

        target: sddm
    }

    Words {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(20, root.line - 260)
        text: clock.now.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
        font.pixelSize: 54
        font.bold: true

        Timer {
            id: clock

            property date now: new Date()

            interval: 5000
            repeat: true
            running: true
            onTriggered: now = new Date()
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.line + 30
        spacing: 14

        Flow {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, root.width - 80)
            spacing: 6

            Repeater {
                id: people

                model: userModel

                Key {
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

        Field {
            id: nameField

            visible: root.other
            anchors.horizontalCenter: parent.horizontalCenter
            hint: qsTr("User name")
            onSent: field.forceActiveFocus()
        }

        Field {
            id: field

            anchors.horizontalCenter: parent.horizontalCenter
            hint: qsTr("Password")
            secret: TextInput.Password
            onSent: root.enter()
        }

        Words {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 22
            text: root.busy ? qsTr("Opening…") : root.trouble || (keyboard.capsLock ? qsTr("Caps Lock is on") : "")
            color: root.trouble ? "#ffc061" : "#9dbdb7"
        }

        Key {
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
        Key {
            visible: keyboard.layouts.length > 1
            text: qsTr("Keyboard: %1").arg(keyboard.layouts[keyboard.currentLayout]?.longName ?? "")
            onUsed: keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length
        }

        Key {
            visible: sessions.count > 1
            text: sessions.itemAt(root.session)?.name ?? ""
            onUsed: root.session = (root.session + 1) % sessions.count
        }

        Key {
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

        Key {
            visible: sddm.canSuspend
            text: qsTr("Sleep")
            onUsed: sddm.suspend()
        }

        Key {
            visible: sddm.canReboot
            text: qsTr("Restart")
            onUsed: sddm.reboot()
        }

        Key {
            visible: sddm.canPowerOff
            text: qsTr("Turn off")
            onUsed: sddm.powerOff()
        }
    }
}
