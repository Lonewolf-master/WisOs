import QtQuick

// What concerns the whole PC.
Column {
    id: menu

    signal done

    component Choice: MenuLine {
        property var act

        onUsed: {
            act();
            menu.done();
        }
    }

    Choice {
        text: qsTr("About this PC")
        act: () => Actions.ourSettings("about")
    }

    Choice {
        text: qsTr("Settings…")
        act: () => Actions.ourSettings("")
    }

    Choice {
        text: qsTr("Program store…")
        act: () => Actions.start("org.kde.discover")
    }

    MenuGap {}

    // The mouse becomes a cross; the next click ends that program.
    Choice {
        text: qsTr("End a program that hangs…")
        act: () => Actions.endProgram()
    }

    MenuGap {}

    Choice {
        text: qsTr("Sleep")
        act: () => Actions.sleep()
    }

    Choice {
        text: qsTr("Restart…")
        act: () => Actions.restart()
    }

    Choice {
        text: qsTr("Turn off…")
        act: () => Actions.turnOff()
    }

    MenuGap {}

    Choice {
        text: qsTr("Lock the screen")
        act: () => Actions.lock()
    }

    Choice {
        text: qsTr("Another user…")
        act: () => Actions.otherUser()
    }

    Choice {
        text: qsTr("Sign out…")
        act: () => Actions.signOut()
    }
}
