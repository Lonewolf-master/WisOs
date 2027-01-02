import QtQuick
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.private.sessions
import "file:///usr/share/wisos/start"

// The lock screen of WisOs. KDE's program locks, asks PAM and decides; it does not
// end before it has the right answer, whatever is written here. If this file had
// a mistake, KDE would show a plain screen of its own instead.
Water {
    id: root

    // KDE looks for these names.
    property bool locked: false
    property bool viewVisible: false
    property bool suspendToRamSupported: false
    property bool suspendToDiskSupported: false
    property string notification: ""
    signal suspendToDisk
    signal suspendToRam
    signal clearPassword

    property bool waiting: false
    // A password is being checked. KDE only listens while it asks for one: what is
    // sent in between would be lost.
    property bool checking: false
    // Enter was pressed before KDE listens again: it counts as soon as it does.
    property bool sendLater: false
    // A finger was enough: then a key or a click opens, so that a hand that only
    // touches the PC does not show the desktop to everybody.
    property bool opened: false

    asking: true
    moving: false
    line: Math.floor(height / 2 - 20)
    implicitWidth: 800
    implicitHeight: 600
    Component.onCompleted: begin()
    onViewVisibleChanged: if (viewVisible)
        begin()
    onClearPassword: field.empty()

    function begin(): void {
        authenticator.startAuthenticating();
        field.forceActiveFocus();
    }

    function send(): void {
        if (!sendLater || waiting || checking)
            return;
        sendLater = false;
        field.sent();
    }

    function asks(): void {
        checking = false;
        send();
    }

    // Whatever happens to the check, the field must not stay deaf.
    Timer {
        interval: 20000
        running: root.checking
        onTriggered: root.asks()
    }

    Connections {
        function onFailed(kind): void {
            // Others, such as the finger, simply go on waiting.
            if (kind !== 0)
                return;
            root.checking = false;
            root.waiting = true;
            root.notification = qsTr("Wrong password. Please try again.");
            pause.restart();
        }

        function onSucceeded(): void {
            if (authenticator.hadPrompt)
                Qt.quit();
            else
                root.opened = true;
        }

        function onInfoMessageChanged(): void {
            if (authenticator.infoMessage)
                root.notification = authenticator.infoMessage;
        }

        function onErrorMessageChanged(): void {
            if (authenticator.errorMessage)
                root.notification = authenticator.errorMessage;
        }

        function onPromptForSecretChanged(): void {
            field.forceActiveFocus();
            root.asks();
        }

        function onPromptChanged(): void {
            root.asks();
        }

        target: authenticator
    }

    // Guessing many passwords quickly must not work. Writing goes on meanwhile,
    // so that no letter of the next try is lost.
    Timer {
        id: pause

        interval: 3000
        onTriggered: {
            root.waiting = false;
            root.notification = "";
            root.begin();
            soon.restart();
        }
    }

    // With two screens the question may have come before this one had waited.
    Timer {
        id: soon

        interval: 500
        onTriggered: root.send()
    }

    SessionManagement {
        id: sessions

        onAboutToSuspend: field.empty()
    }

    KeyboardIndicator.KeyState {
        id: caps

        key: Qt.Key_CapsLock
    }

    WaterDate {
        line: root.line
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.line + 30
        spacing: 14

        WaterWords {
            anchors.horizontalCenter: parent.horizontalCenter
            text: kscreenlocker_userName
            font.pixelSize: 20
            font.bold: true
        }

        WaterField {
            id: field

            visible: !root.opened
            opacity: root.waiting ? 0.5 : 1
            anchors.horizontalCenter: parent.horizontalCenter
            hint: qsTr("Password")
            secret: TextInput.Password
            onTextChanged: root.sendLater = false
            onSent: {
                if (root.waiting || root.checking) {
                    root.sendLater = true;
                    return;
                }
                root.checking = true;
                root.notification = "";
                authenticator.respond(text);
                empty();
            }
            Keys.onEscapePressed: empty()
        }

        WaterWords {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 22
            text: root.notification || (caps.locked ? qsTr("Caps Lock is on") : "")
            color: root.notification ? "#ffc061" : "#9dbdb7"
        }

        WaterKey {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.opened
            focus: root.opened
            text: qsTr("Open")
            chosen: true
            onUsed: Qt.quit()
            onVisibleChanged: if (visible)
                forceActiveFocus()
        }
    }

    // Each on its own: without these parts the screen still has to open.
    Loader {
        anchors.horizontalCenter: parent.horizontalCenter
        // Only where it does not cover the password.
        visible: y > root.line + 180
        y: Math.min(root.line + 210, parent.height - 94)
        source: "SongCard.qml"
    }

    Loader {
        x: parent.width - width - 28
        y: 24
        source: "PowerSign.qml"
    }

    Loader {
        x: 24
        y: parent.height - height - 20
        source: "KeyboardKey.qml"
    }

    Row {
        x: parent.width - width - 24
        y: parent.height - height - 20
        spacing: 6

        WaterKey {
            visible: sessions.canSwitchUser
            text: qsTr("Another user")
            onUsed: {
                field.empty();
                sessions.switchUser();
            }
        }

        WaterKey {
            visible: root.suspendToRamSupported
            text: qsTr("Sleep")
            onUsed: root.suspendToRam()
        }
    }
}
