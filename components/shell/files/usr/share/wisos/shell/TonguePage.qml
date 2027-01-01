import QtQuick

// Settings, General: language and country.
Column {
    id: page

    // "language", "country" or nothing.
    property string choosing: ""

    spacing: 4
    Component.onCompleted: Tongue.refresh()

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
    }

    component Asked: Column {
        id: asked

        required property string what
        required property string title
        required property string now
        readonly property bool land: what === "country"

        width: page.width
        spacing: 4

        SettingsRow {
            text: asked.now ? `${asked.title}: ${Tongue.nameOf(asked.now, asked.land)}` : asked.title
            onUsed: {
                page.choosing = page.choosing === asked.what ? "" : asked.what;
                words.text = "";
                if (words.visible)
                    words.input.forceActiveFocus();
            }
        }

        Field {
            id: words

            visible: page.choosing === asked.what
            width: page.width
            hint: asked.land ? qsTr("Name of the country") : qsTr("Name of the language")
        }

        Repeater {
            model: words.visible ? Tongue.find(words.text, asked.land) : []

            SettingsRow {
                required property var modelData

                text: `${Tongue.nameOf(modelData.code, false)}, ${Tongue.nameOf(modelData.code, true)}`
                chosen: modelData.code === asked.now
                leads: false
                onUsed: {
                    page.choosing = "";
                    Tongue.choose(asked.what, modelData.code);
                }
            }
        }
    }

    Asked {
        what: "language"
        title: qsTr("Language of programs")
        now: Tongue.language
    }

    Note {
        // True until somebody translates them.
        text: qsTr("The parts that WisOs made itself speak only English for now.")
    }

    Asked {
        what: "country"
        title: qsTr("Dates, numbers and money as in")
        now: Tongue.country
    }

    Note {
        visible: text
        text: Tongue.busy ? qsTr("One moment. Maybe your password is asked for.") : Tongue.trouble || (Tongue.changed ? qsTr("Sign out and in again to see it.") : "")
        color: Tongue.trouble ? Theme.sun : Theme.soft
    }
}
