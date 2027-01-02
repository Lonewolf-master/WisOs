import QtQuick
import org.kde.plasma.workspace.keyboardlayout

// The keyboard layout in use, when there is more than one; a click takes the next.
Item {
    id: sign

    readonly property var names: layout.layoutsList
    readonly property var now: names[layout.layout] ?? null
    // Two of one language look the same, so these get a number.
    readonly property bool twice: now !== null && names.filter(one => one.shortName === now.shortName).length > 1

    visible: names.length > 1
    width: visible ? word.implicitWidth + 12 : 0
    height: 30
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Keyboard: %1").arg(now?.longName ?? "")
    Accessible.onPressAction: layout.switchToNextLayout()

    KeyboardLayout {
        id: layout
    }

    Words {
        id: word

        anchors.centerIn: parent
        text: !sign.now ? "" : (sign.now.displayName || sign.now.shortName).toUpperCase() + (sign.twice ? " " + (layout.layout + 1) : "")
        font.pixelSize: 15
    }

    MouseArea {
        anchors.fill: parent
        onClicked: layout.switchToNextLayout()
    }
}
