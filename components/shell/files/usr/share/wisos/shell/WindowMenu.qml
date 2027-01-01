import QtQuick

// What can be done with the window in front. Every program has this, also one
// that does not hand over its own menus.
Column {
    id: menu

    readonly property string window: Windows.front?.id ?? ""
    readonly property var about: Windows.state(window)

    signal done

    component Choice: MenuLine {
        property string act

        onUsed: {
            Windows.act(menu.window, act);
            menu.done();
        }
    }

    Choice {
        text: qsTr("Put away")
        act: "minimize"
    }

    Choice {
        text: qsTr("As large as the screen")
        ticked: menu.about?.large ?? false
        act: "maximize"
    }

    Choice {
        text: qsTr("Full screen")
        ticked: menu.about?.full ?? false
        act: "fullscreen"
    }

    Choice {
        text: qsTr("Always in front")
        ticked: menu.about?.above ?? false
        act: "above"
    }

    MenuGap {}

    MenuLine {
        text: qsTr("All windows of this program")
        onUsed: {
            Windows.spread(menu.window);
            menu.done();
        }
    }

    MenuLine {
        visible: Desk.stage
        text: qsTr("On the stage alone")
        onUsed: {
            Windows.alone(menu.window);
            menu.done();
        }
    }

    Repeater {
        model: Desk.desktops.length > 1 ? Desk.desktops : []

        MenuLine {
            required property var modelData

            text: qsTr("Move to %1").arg(modelData.name)
            enabled: !modelData.here
            onUsed: {
                Windows.moveTo(menu.window, modelData.id);
                menu.done();
            }
        }
    }

    MenuGap {}

    Choice {
        text: qsTr("Close")
        act: "close"
    }
}
