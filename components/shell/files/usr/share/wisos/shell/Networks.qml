import QtQuick
import Quickshell

// The Wi-Fi networks nearby. A click connects; a new one asks for its password here.
Column {
    id: networks

    property bool up: false
    // The name of the one whose password is asked for, and what went wrong with it.
    property string asked: ""
    property string trouble: ""

    signal done

    function use(one): void {
        trouble = "";
        if (one.connected) {
            Wifi.leave();
        } else if (one.known || one.lock === "open") {
            asked = "";
            Wifi.join(one.name, "");
        } else if (one.lock === "password") {
            asked = one.name;
            field.text = "";
            field.forceActiveFocus();
        } else {
            // Networks of companies and schools need names and certificates.
            done();
            Actions.networkSettings();
        }
    }

    function send(): void {
        // Shorter ones do not exist, so this is a slip.
        if (!asked || field.text.length < 8) {
            trouble = qsTr("A Wi-Fi password has at least 8 characters.");
            return;
        }
        trouble = "";
        Wifi.join(asked, field.text);
        field.text = "";
    }

    spacing: 8
    onUpChanged: {
        asked = "";
        trouble = "";
        field.text = "";
    }

    // Looking for networks costs power, so only while somebody looks.
    Binding {
        target: Wifi
        property: "watching"
        value: networks.up
    }

    Connections {
        target: Wifi
        enabled: networks.up

        function onFailed(which: string, password: bool): void {
            const ask = password && Wifi.all.some(one => one.name === which && one.lock === "password");
            networks.trouble = (ask ? qsTr("%1 did not accept the password.") : qsTr("Could not connect to %1.")).arg(which);
            if (ask) {
                networks.asked = which;
                field.forceActiveFocus();
            }
        }

        function onNameChanged(): void {
            if (Wifi.name && networks.asked === Wifi.name)
                networks.asked = "";
        }
    }

    Words {
        text: qsTr("Wi-Fi")
        font.pixelSize: 19
        font.bold: true
    }

    Words {
        visible: !Wifi.on || list.count === 0
        width: parent.width
        wrapMode: Text.Wrap
        text: Wifi.on ? qsTr("Looking for networks…") : qsTr("Wi-Fi is off.")
        color: Theme.soft
    }

    ListView {
        id: list

        width: parent.width
        height: Math.min(contentHeight, 300)
        clip: true
        spacing: 2
        model: ScriptModel {
            objectProp: "name"
            values: Wifi.on && networks.up ? Wifi.all : []
        }

        delegate: Rectangle {
            id: one

            required property var modelData

            width: list.width
            height: 48
            radius: 10
            color: area.containsMouse || networks.asked === modelData.name ? Theme.dip : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name
            Accessible.description: state.text
            Accessible.onPressAction: networks.use(modelData)

            Sign {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                source: `network-wireless-signal-${["weak", "ok", "good", "excellent"][Math.min(3, Math.floor(one.modelData.strength * 4))]}`
            }

            Column {
                x: 42
                width: parent.width - 52
                anchors.verticalCenter: parent.verticalCenter

                Words {
                    width: parent.width
                    text: one.modelData.name
                    font.bold: one.modelData.connected
                }

                Words {
                    id: state

                    visible: text
                    width: parent.width
                    text: one.modelData.changing ? qsTr("Connecting…") : one.modelData.connected ? qsTr("Connected. Click to disconnect.") : one.modelData.lock === "open" ? qsTr("Open: others can read along") : one.modelData.known ? qsTr("Known") : ""
                    color: Theme.soft
                    font.pixelSize: 12
                }
            }

            MouseArea {
                id: area

                anchors.fill: parent
                hoverEnabled: true
                onClicked: networks.use(one.modelData)
            }
        }
    }

    Rectangle {
        visible: networks.asked !== ""
        width: parent.width
        height: 44
        radius: 12
        color: Theme.dip
        border.color: Theme.sun
        border.width: field.activeFocus ? 2 : 0

        TextInput {
            id: field

            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 60
            verticalAlignment: TextInput.AlignVCenter
            echoMode: eye.shown ? TextInput.Normal : TextInput.Password
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
            color: Theme.text
            font.family: Theme.letters
            font.pixelSize: 16
            clip: true
            Accessible.role: Accessible.EditableText
            Accessible.passwordEdit: true
            Accessible.name: hint.text
            onAccepted: networks.send()

            Words {
                id: hint

                visible: !field.text
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                text: qsTr("Password of %1").arg(networks.asked)
                color: Theme.soft
            }
        }

        TextKey {
            id: eye

            property bool shown: false

            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: shown ? qsTr("Hide") : qsTr("Show")
            onUsed: shown = !shown
        }
    }

    Words {
        visible: text
        width: parent.width
        wrapMode: Text.Wrap
        text: networks.trouble
        color: Theme.text
    }

    Row {
        spacing: 2

        TextKey {
            visible: networks.asked !== ""
            text: qsTr("Connect")
            onUsed: networks.send()
        }

        TextKey {
            text: qsTr("More settings…")
            onUsed: {
                networks.done();
                Actions.networkSettings();
            }
        }
    }
}
