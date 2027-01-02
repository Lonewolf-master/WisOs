// The picture behind everything, and which ones there are to choose from.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: picture

    readonly property string usual: "/usr/share/wallpapers/WisOs/contents/images/2560x1440.jpg"
    // A picture that is gone must not leave an empty screen.
    property string broken: ""
    readonly property string wanted: saved.text().trim()
    readonly property string now: wanted && wanted !== broken ? wanted : usual
    property var all: []

    function use(path: string): void {
        broken = "";
        saved.setText(path + "\n");
    }

    function choose(): void {
        ask.running = true;
    }

    FileView {
        id: saved

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/wisos-wallpaper`
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    Process {
        running: true
        command: ["sh", "-c", "ls /usr/share/wallpapers/WisOs*/contents/images/*"]
        stdout: StdioCollector {
            onStreamFinished: picture.all = text.trim().split("\n").filter(one => one)
        }
    }

    Process {
        id: ask

        command: ["kdialog", "--title", qsTr("Your own picture"), "--getopenfilename", Quickshell.env("HOME") + "/Pictures", "image/jpeg image/png image/webp"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim())
                picture.use(text.trim())
        }
    }
}
