import QtQuick
import Quickshell.Services.SystemTray
import org.kde.kirigami as Kirigami

// Small icons of programs that go on in the background.
Row {
    id: tray

    required property var window

    spacing: 10

    Repeater {
        model: SystemTray.items

        Item {
            id: one

            required property var modelData

            function menu(): void {
                const place = one.mapToItem(null, 0, one.height + 6);
                modelData.display(tray.window, place.x, place.y);
            }

            visible: modelData.status !== Status.Passive
            width: 18
            height: 18
            Accessible.role: Accessible.Button
            Accessible.name: modelData.title || modelData.id
            Accessible.onPressAction: modelData.activate()

            Kirigami.Icon {
                anchors.fill: parent
                source: one.modelData.icon
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (one.modelData.hasMenu && (mouse.button === Qt.RightButton || one.modelData.onlyMenu))
                        one.menu();
                    else
                        one.modelData.activate();
                }
            }
        }
    }
}
