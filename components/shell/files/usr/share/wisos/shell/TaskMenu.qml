import QtQuick

// What can be done with a program of the Dock. The same choices in every design.
Column {
    id: menu

    property var about: null
    property int index: -1
    readonly property var windows: about?.windows ?? []
    // For the tests.
    readonly property string choices: about ? [about.name, ...windows.map(one => one.title), ...about.actions.map(one => one.name), about.kept ? "kept" : "not kept"].join("\n") : ""

    signal done

    function begin(index: int): void {
        menu.index = index;
        about = Windows.about(index);
    }

    component Choice: Rectangle {
        id: choice

        property alias text: words.text
        signal used

        width: menu.width
        height: 36
        radius: 10
        color: area.containsMouse ? Theme.dip : "transparent"
        Accessible.role: Accessible.MenuItem
        Accessible.name: text
        Accessible.onPressAction: used()

        Words {
            id: words

            x: 12
            width: parent.width - 24
            anchors.verticalCenter: parent.verticalCenter
        }

        MouseArea {
            id: area

            anchors.fill: parent
            hoverEnabled: true
            onClicked: choice.used()
        }
    }

    component Gap: Item {
        width: menu.width
        height: 11

        Rectangle {
            y: 5
            width: parent.width
            height: 1
            color: Theme.edge
        }
    }

    Words {
        x: 12
        width: parent.width - 24
        height: 32
        text: menu.about?.name ?? ""
        font.bold: true
    }

    // More than ten would not fit on a small screen.
    Repeater {
        model: menu.windows.slice(0, 10)

        Choice {
            id: one

            required property var modelData

            text: modelData.title
            onUsed: {
                Windows.show(modelData.id);
                menu.done();
            }

            Rectangle {
                visible: one.modelData.closable
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 28
                radius: 8
                color: cross.containsMouse ? Theme.accent : Theme.water
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Close %1").arg(one.modelData.title)
                Accessible.onPressAction: cross.clicked(null)

                Words {
                    anchors.centerIn: parent
                    text: "×"
                    color: cross.containsMouse ? Theme.water : Theme.text
                    font.pixelSize: 18
                }

                MouseArea {
                    id: cross

                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        Windows.close([one.modelData.id]);
                        menu.done();
                    }
                }
            }
        }
    }

    Choice {
        visible: menu.windows.length > 1
        text: qsTr("Show them side by side")
        onUsed: {
            const first = menu.windows[0].id;
            menu.done();
            Windows.spread(first);
        }
    }

    Gap {
        visible: menu.windows.length > 0
    }

    // Many programs bring this among their own actions.
    Choice {
        visible: menu.windows.length > 0 && !(menu.about?.actions ?? []).some(one => /new.window/i.test(one.id))
        text: qsTr("New window")
        onUsed: {
            Windows.another(menu.index);
            menu.done();
        }
    }

    Repeater {
        model: (menu.about?.actions ?? []).slice(0, 8)

        Choice {
            required property var modelData

            text: modelData.name
            onUsed: {
                modelData.execute();
                menu.done();
            }
        }
    }

    Gap {
        visible: menu.windows.length > 0 || (menu.about?.actions.length ?? 0) > 0
    }

    Choice {
        text: menu.about?.kept ? qsTr("Take out of the Dock") : qsTr("Keep in the Dock")
        onUsed: {
            Windows.keep(menu.about.link, !menu.about.kept);
            menu.done();
        }
    }

    Choice {
        visible: menu.windows.some(one => one.closable)
        text: menu.windows.length > 1 ? qsTr("Close all %1 windows").arg(menu.windows.length) : qsTr("Close")
        onUsed: {
            Windows.close(menu.windows.filter(one => one.closable).map(one => one.id));
            menu.done();
        }
    }
}
