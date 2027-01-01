// Pictures of the screen: where they go. Nothing is kept before the user says so.
pragma Singleton

import QtCore
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: shots

    readonly property string taken: Quickshell.env("WISOS_FILE") || ""
    readonly property bool window: Quickshell.env("WISOS_SHOT") === "window"
    readonly property string folder: decodeURIComponent(String(StandardPaths.writableLocation(StandardPaths.PicturesLocation)).replace("file://", "")) + "/Screenshots"
    property string trouble: ""

    signal done

    function name(): string {
        return `${folder}/${new Date().toLocaleString(Qt.locale("en"), "yyyy-MM-dd HH.mm.ss")}.png`;
    }

    // "grabbed" is a piece of the picture; "what" is copy, save or change.
    function use(grabbed: var, what: string): void {
        const beside = taken.replace(/[^/]*$/, "piece.png");
        if (work.running || !grabbed.saveToFile(beside)) {
            trouble = qsTr("This did not work.");
            return;
        }
        // A name that is taken already gets no second picture over it.
        work.command = what === "copy" ? ["sh", "-c", 'wl-copy --type image/png <"$1"', "sh", beside] : ["sh", "-c", 'mkdir -p "$2" && cp --update=none-fail -- "$1" "$3" && if [ "$4" = change ]; then kstart wisos-program pictures "$3"; else notify-send --app-name=Screenshot --icon=wisos-screenshot "Picture saved" "Pictures/Screenshots"; fi', "sh", beside, folder, name(), what];
        work.running = true;
    }

    Process {
        id: work

        onExited: code => {
            if (code === 0)
                shots.done();
            else
                shots.trouble = qsTr("This could not be saved.");
        }
    }
}
