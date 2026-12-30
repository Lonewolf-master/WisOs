// The island as its own small window at the top middle of the screen. Clicking
// it opens the controls inside the same black shape.
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmaCore.Dialog {
    id: window
    required property var island
    property bool open: false
    readonly property rect screenArea: island.screenArea

    // KDE treats this like a panel that windows may go under: it stays above
    // normal windows, below a full-screen video, and never takes the keyboard.
    type: PlasmaCore.Dialog.Dock
    location: PlasmaCore.Types.Floating
    backgroundHints: PlasmaCore.Dialog.NoBackground
    flags: Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus
    hideOnWindowDeactivate: false
    visible: island.floating && island.active
    onVisibleChanged: {
        if (!visible) {
            open = false;
        }
    }

    x: Math.round(screenArea.x + (screenArea.width - width) / 2)
    y: Math.round(screenArea.y + Kirigami.Units.smallSpacing)

    mainItem: Item {
        width: window.open ? details.width + Kirigami.Units.gridUnit * 2 : pill.width
        height: window.open ? pill.height + details.height + Kirigami.Units.gridUnit : pill.height

        Rectangle {
            anchors.fill: parent
            visible: window.open
            radius: Kirigami.Units.gridUnit
            color: "black"
        }

        Pill {
            id: pill
            anchors.horizontalCenter: parent.horizontalCenter
            island: window.island
            vertical: false
            height: Kirigami.Units.gridUnit * 2
            width: Math.max(height * 3, wanted)
            onDetailsRequested: window.open = !window.open
        }

        Details {
            id: details
            visible: window.open
            anchors.top: pill.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Kirigami.Units.gridUnit * 20
            height: implicitHeight
            island: window.island
            Kirigami.Theme.inherit: false
            Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
            Kirigami.Theme.textColor: "white"
        }
    }
}
