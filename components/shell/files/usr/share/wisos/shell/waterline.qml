//@ pragma UseQApplication
// The "Waterline" design. Runs in Quickshell on top of KWin.
import QtQuick
import Quickshell

ShellRoot {
    Ground {
        id: ground

        picture: Wallpaper {
            required property var modelData

            screen: modelData
        }

        line: Line {
            id: one

            required property var modelData

            screen: modelData
            Component.onCompleted: ground.add(one)
            Component.onDestruction: ground.remove(one)
        }
    }
}
