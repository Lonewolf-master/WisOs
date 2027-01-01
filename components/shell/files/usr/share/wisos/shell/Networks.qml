import QtQuick
import Quickshell
import Quickshell.Networking

// The Wi-Fi networks nearby. A click connects; a new one asks for its password here.
Column {
    id: networks

    property bool up: false
    readonly property var wifi: Networking.devices.values.find(one => one.type === DeviceType.Wifi) ?? null
    // The one whose password is asked for, and what went wrong with it.
    property var asked: null
    property string trouble: ""

    signal done

    function needsPassword(one): bool {
        return [WifiSecurityType.Sae, WifiSecurityType.Wpa2Psk, WifiSecurityType.WpaPsk].includes(one.security);
    }

    function use(one): void {
        trouble = "";
        if (one.connected) {
            one.disconnect();
        } else if (one.known || [WifiSecurityType.Open, WifiSecurityType.Owe].includes(one.security)) {
            asked = null;
            one.connect();
        } else if (needsPassword(one)) {
            asked = one;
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
        asked.connectWithPsk(field.text);
        field.text = "";
    }

    spacing: 8
    onUpChanged: {
        asked = null;
        trouble = "";
        field.text = "";
    }

    // Looking for networks costs power, so only while somebody looks.
    Binding {
        when: networks.wifi !== null
        target: networks.wifi
        property: "scannerEnabled"
        value: networks.up
    }

    Words {
        text: qsTr("Wi-Fi")
        font.pixelSize: 19
        font.bold: true
    }

    Words {
        visible: !Networking.wifiEnabled || list.count === 0
        width: parent.width
        wrapMode: Text.Wrap
        text: Networking.wifiEnabled ? qsTr("Looking for networks…") : qsTr("Wi-Fi is off.")
        color: Theme.soft
    }

    ListView {
        id: list

        width: parent.width
        height: Math.min(contentHeight, 300)
        clip: true
        spacing: 2
        model: ScriptModel {
            // By quarters of strength, or they would change places all the time.
            values: Networking.wifiEnabled && networks.up ? [...(networks.wifi?.networks.values ?? [])].filter(one => one.name).sort((a, b) => b.connected - a.connected || b.known - a.known || Math.round(b.signalStrength * 4) - Math.round(a.signalStrength * 4) || a.name.localeCompare(b.name)) : []
        }

        delegate: Rectangle {
            id: one

            required property var modelData

            width: list.width
            height: 48
            radius: 10
            color: area.containsMouse || networks.asked === modelData ? Theme.dip : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name
            Accessible.description: state.text
            Accessible.onPressAction: networks.use(modelData)

            Connections {
                target: one.modelData

                function onConnectionFailed(reason): void {
                    const wrong = [ConnectionFailReason.NoSecrets, ConnectionFailReason.WifiAuthTimeout, ConnectionFailReason.WifiClientDisconnected].includes(reason);
                    networks.trouble = wrong && networks.needsPassword(one.modelData) ? qsTr("%1 did not accept the password.").arg(one.modelData.name) : qsTr("Could not connect to %1.").arg(one.modelData.name);
                    if (wrong && networks.needsPassword(one.modelData)) {
                        networks.asked = one.modelData;
                        field.forceActiveFocus();
                    }
                }

                function onConnectedChanged(): void {
                    if (one.modelData.connected && networks.asked === one.modelData)
                        networks.asked = null;
                }
            }

            Sign {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                source: `network-wireless-signal-${["weak", "ok", "good", "excellent"][Math.min(3, Math.floor(one.modelData.signalStrength * 4))]}`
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
                    text: one.modelData.stateChanging ? qsTr("Connecting…") : one.modelData.connected ? qsTr("Connected. Click to disconnect.") : one.modelData.security === WifiSecurityType.Open ? qsTr("Open: others can read along") : one.modelData.known ? qsTr("Known") : ""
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
        visible: networks.asked !== null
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
                text: qsTr("Password of %1").arg(networks.asked?.name ?? "")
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
            visible: networks.asked !== null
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
