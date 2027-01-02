import QtQuick
import Quickshell
import Quickshell.Wayland
import org.kde.kirigami as Kirigami

// One piece of work on the stage, the others small at the side. A click brings one
// to the middle; the right button keeps it together with what is there now.
PanelWindow {
    id: stage

    readonly property var waiting: Windows.aside.slice(0, 6)

    anchors.left: true
    anchors.top: true
    anchors.bottom: true
    implicitWidth: 124
    exclusiveZone: waiting.length ? 124 : 0
    color: "transparent"
    WlrLayershell.namespace: "wisos-stage"
    WlrLayershell.layer: WlrLayer.Bottom
    mask: Region {
        item: cards
    }

    Column {
        id: cards

        anchors.centerIn: parent
        spacing: 12

        Repeater {
            model: stage.waiting

            Rectangle {
                id: card

                required property var modelData

                width: 100
                height: 82
                radius: 16
                color: area.containsMouse ? Theme.water : Qt.alpha(Theme.water, 0.82)
                border.color: Theme.edge
                border.width: 1
                scale: area.pressed ? 0.96 : 1
                Accessible.role: Accessible.Button
                Accessible.name: modelData.title
                Accessible.onPressAction: Windows.show(modelData.ids[0])

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 10
                    spacing: -12

                    Repeater {
                        model: card.modelData.icons.slice(0, 3)

                        Kirigami.Icon {
                            required property var modelData

                            width: 40
                            height: 40
                            source: modelData
                        }
                    }
                }

                Words {
                    x: 8
                    y: 56
                    width: parent.width - 16
                    horizontalAlignment: Text.AlignHCenter
                    text: card.modelData.title
                    font.pixelSize: 12
                }

                MouseArea {
                    id: area

                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => mouse.button === Qt.RightButton ? Windows.join(card.modelData.ids[0]) : Windows.show(card.modelData.ids[0])
                    onPressAndHold: Windows.join(card.modelData.ids[0])
                }
            }
        }
    }
}
