import QtQuick

// Settings, Updates: what waits, and whether it comes by itself.
Column {
    id: page

    readonly property var now: Updates.now

    spacing: 4
    Component.onCompleted: Updates.refresh()

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
        textFormat: Text.PlainText
    }

    Words {
        width: page.width
        topPadding: 10
        font.pixelSize: 17
        font.bold: true
        text: {
            if (Updates.busy)
                return qsTr("Working…");
            if (!page.now?.known)
                return qsTr("Looking…");
            return Updates.waiting.length ? qsTr("Updates waiting: %1").arg(Updates.waiting.length) : qsTr("No updates are waiting");
        }
    }

    Note {
        visible: Updates.busy
        text: qsTr("You can go on working, and close this window. Do not switch the PC off.")
    }

    Note {
        visible: !Updates.busy && Updates.repairs > 0
        text: qsTr("Security repairs among them: %1").arg(Updates.repairs)
    }

    Note {
        visible: !Updates.busy && (page.now?.checked ?? 0) > 0
        text: qsTr("Last asked: %1").arg(new Date((page.now?.checked ?? 0) * 1000).toLocaleString(Qt.locale(), Locale.ShortFormat))
    }

    Note {
        visible: !Updates.busy && (page.now?.failed ?? false)
        text: qsTr("The last try did not work. Check the internet connection, then try again.")
        color: Theme.sun
    }

    Note {
        visible: page.now?.restart ?? false
        text: qsTr("Restart the PC when it suits you, so that the newest parts are used.")
        color: Theme.sun
    }

    Note {
        visible: page.now?.live ?? false
        text: qsTr("WisOs runs from a stick now. Updates can be installed once it is installed on the PC.")
    }

    Note {
        visible: text
        text: Updates.trouble
        color: Theme.sun
    }

    Flow {
        width: page.width
        spacing: 4

        TextKey {
            text: qsTr("Look for updates")
            enabled: !Updates.busy
            onUsed: Updates.check()
        }

        TextKey {
            visible: Updates.waiting.length > 0 && !page.now?.live
            text: qsTr("Install them")
            enabled: !Updates.busy
            onUsed: Updates.set("install")
        }
    }

    Switch {
        width: page.width
        name: qsTr("Security repairs by themselves")
        detail: qsTr("Also WisOs' own updates; never while data is counted")
        sign: ""
        there: page.now !== null && !Updates.busy
        on: page.now?.auto ?? false
        onUsed: Updates.set(on ? "auto-" : "auto")
    }

    Note {
        visible: page.now !== null && !page.now.auto
        text: qsTr("Security repairs now come only when you install them here.")
        color: Theme.sun
    }

    Note {
        visible: !Updates.busy && Updates.waiting.length > 0
        text: Updates.waiting.slice(0, 12).map(one => one.name).join(", ") + (Updates.waiting.length > 12 ? " …" : "")
    }
}
