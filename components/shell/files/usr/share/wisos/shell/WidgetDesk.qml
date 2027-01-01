import QtQuick

// The widgets on the desktop. Drag one to move it; the right button takes it away.
Item {
    id: desk

    Repeater {
        model: Widgets.mine

        Widget {
            id: one

            required property var modelData

            name: modelData.name
            look: modelData.look
            colour: modelData.colour
            // In the middle of the screen, also when the tab at the side takes room.
            x: modelData.middle ? (desk.width + desk.anchors.rightMargin - width) / 2 : Math.max(8, Math.min(desk.width - width - 8, desk.width - width - modelData.right))
            y: modelData.middle ? desk.height * 0.24 : Math.max(8, Math.min(desk.height - height - 8, modelData.top))

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
                drag.target: one
                onReleased: mouse => {
                    if (mouse.button !== Qt.LeftButton || !drag.active)
                        return;
                    // To the nearest place on a grid, so they stand in line.
                    const near = at => Math.round(at / 20) * 20;
                    Widgets.move(one.modelData.id, near(desk.width - one.width - one.x), near(one.y));
                }
                onClicked: mouse => {
                    away.visible = mouse.button === Qt.RightButton;
                    if (mouse.button === Qt.LeftButton)
                        one.press(mouse.x, mouse.y);
                }
                onExited: away.visible = false
                hoverEnabled: true

                Rectangle {
                    id: away

                    visible: false
                    anchors.centerIn: parent
                    width: take.width + 8
                    height: take.height + 8
                    radius: 12
                    color: Theme.water
                    border.color: Theme.edge

                    TextKey {
                        id: take

                        anchors.centerIn: parent
                        text: qsTr("Take away")
                        onUsed: Widgets.remove(one.modelData.id)
                    }
                }
            }
        }
    }
}
