//@ pragma UseQApplication
// The "Horizon" design. Runs in Quickshell on top of KWin.
import QtQuick
import Quickshell

ShellRoot {
    Ground {
        id: ground

        picture: Scenery {
            required property var modelData

            screen: modelData
        }

        line: Shore {
            id: one

            required property var modelData

            screen: modelData
            Component.onCompleted: ground.add(one)
            Component.onDestruction: ground.remove(one)
        }
    }
}
