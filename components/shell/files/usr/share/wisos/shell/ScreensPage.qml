import QtQuick

// Settings, Displays: the size of each screen, how large things are on it, and how it stands.
Column {
    id: page

    readonly property var turns: [["normal", qsTr("Upright")], ["left", qsTr("Turned left")], ["right", qsTr("Turned right")], ["inverted", qsTr("Upside down")]]
    readonly property var places: [["one", qsTr("Only this PC")], ["same", qsTr("The same picture on both")], ["right", qsTr("More room on the right")], ["left", qsTr("More room on the left")], ["other", qsTr("Only the second screen")]]

    spacing: 4
    Component.onCompleted: Quick.refresh()

    component Title: Words {
        width: page.width
        topPadding: 8
        font.pixelSize: 15
    }

    component Keys: Flow {
        id: keys

        // Each: what it is called inside, and the words for it.
        property var options: []
        property string now: ""
        signal used(string what)

        width: page.width
        spacing: 4

        Repeater {
            model: keys.options

            TextKey {
                required property var modelData

                text: modelData[1]
                chosen: modelData[0] === keys.now
                onUsed: if (!Quick.busy && !chosen)
                    keys.used(modelData[0])
            }
        }
    }

    ScreensAsk {}

    Words {
        visible: text
        width: page.width
        wrapMode: Text.Wrap
        text: Quick.trouble
        color: Theme.sun
        font.pixelSize: 13
    }

    Title {
        visible: Quick.screens.length > 1
        text: qsTr("Two screens")
    }

    Keys {
        visible: Quick.screens.length > 1
        options: page.places
        now: Quick.arrangement
        onUsed: what => Quick.setScreens(what)
    }

    Repeater {
        model: Quick.outputs

        Column {
            id: screen

            required property var modelData
            readonly property var mode: modelData.modes.find(one => one.id === modelData.mode) ?? null
            // Each size once, the largest first, with its quickest mode.
            readonly property var sizes: {
                const best = {};
                for (const one of modelData.modes) {
                    const name = `${one.wide} × ${one.high}`;
                    if (!best[name] || one.rate > best[name].rate)
                        best[name] = one;
                }
                return Object.entries(best).sort((a, b) => b[1].wide * b[1].high - a[1].wide * a[1].high).slice(0, 10);
            }
            readonly property var rates: {
                const all = {};
                for (const one of modelData.modes)
                    if (mode && one.wide === mode.wide && one.high === mode.high)
                        all[Math.round(one.rate)] = all[Math.round(one.rate)] ?? one.id;
                return Object.entries(all).sort((a, b) => b[0] - a[0]);
            }

            width: page.width
            spacing: 4

            Title {
                visible: Quick.outputs.length > 1
                topPadding: 16
                text: screen.modelData.shown
                font.bold: true
            }

            Title {
                text: qsTr("How large things are")
            }

            Keys {
                options: screen.modelData.scales.map(one => [String(one), qsTr("%1 %").arg(one)])
                now: String(screen.modelData.scale)
                onUsed: what => Quick.setScreen(screen.modelData.name, "scale", what)
            }

            Title {
                text: qsTr("Size of the picture")
            }

            Keys {
                options: screen.sizes.map(one => [one[0], one[0]])
                now: screen.mode ? `${screen.mode.wide} × ${screen.mode.high}` : ""
                onUsed: what => Quick.setScreen(screen.modelData.name, "mode", screen.sizes.find(one => one[0] === what)[1].id)
            }

            Title {
                visible: screen.rates.length > 1
                text: qsTr("Pictures in a second")
            }

            Keys {
                visible: screen.rates.length > 1
                options: screen.rates.map(one => [one[0], qsTr("%1 Hz").arg(one[0])])
                now: screen.mode ? String(Math.round(screen.mode.rate)) : ""
                onUsed: what => Quick.setScreen(screen.modelData.name, "mode", screen.rates.find(one => one[0] === what)[1])
            }

            Title {
                text: qsTr("How the screen stands")
            }

            Keys {
                options: page.turns
                now: screen.modelData.turn
                onUsed: what => Quick.setScreen(screen.modelData.name, "turn", what)
            }
        }
    }
}
