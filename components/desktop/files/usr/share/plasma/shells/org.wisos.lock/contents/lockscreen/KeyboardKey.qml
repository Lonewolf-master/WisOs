import QtQuick
import org.kde.plasma.workspace.keyboardlayout
import "file:///usr/share/wisos/start"

// A wrong keyboard layout is the usual reason for a "wrong" password.
WaterKey {
    visible: layout.layoutsList.length > 1
    text: qsTr("Keyboard: %1").arg(layout.layoutsList[layout.layout]?.longName ?? "")
    onUsed: layout.switchToNextLayout()

    KeyboardLayout {
        id: layout
    }
}
