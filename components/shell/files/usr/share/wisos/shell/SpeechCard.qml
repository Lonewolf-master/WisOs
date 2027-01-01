import QtQuick

// In the opened Island: what was said, and where it should go.
Rectangle {
    id: card

    signal done

    visible: Speech.phase !== "" && Speech.phase !== "fetch"
    height: all.height + 28
    radius: 18
    color: Theme.dip

    Column {
        id: all

        x: 16
        y: 14
        width: parent.width - 32
        spacing: 10

        SpeechWave {
            visible: Speech.busy
        }

        Words {
            visible: Speech.phase === "setup"
            width: parent.width
            wrapMode: Text.Wrap
            text: qsTr("Hold %1 and speak: this PC writes it down, without the internet. It needs a speech file first, once: 60 MB.").arg(Speech.keyName)
        }

        // A long speech can be scrolled.
        Flickable {
            visible: Speech.text !== ""
            width: parent.width
            height: Math.min(150, said.implicitHeight)
            contentHeight: said.implicitHeight
            clip: true

            Words {
                id: said

                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: Speech.text
                font.pixelSize: 16
            }
        }

        Words {
            visible: text
            width: parent.width
            wrapMode: Text.Wrap
            text: Speech.trouble
            color: Theme.sun
            font.pixelSize: 13
        }

        Words {
            visible: Speech.phase === "offer"
            text: qsTr("Open it in")
            color: Theme.soft
            font.pixelSize: 13
        }

        Flow {
            visible: Speech.phase === "offer"
            width: parent.width
            spacing: 4

            TextKey {
                text: qsTr("Notes")
                chosen: true
                onUsed: {
                    Speech.keep("notes");
                    card.done();
                }
            }

            TextKey {
                text: qsTr("Text editor")
                onUsed: {
                    Speech.keep("text");
                    card.done();
                }
            }

            TextKey {
                text: qsTr("Only copy")
                onUsed: {
                    Speech.keep("copy");
                    card.done();
                }
            }

            TextKey {
                text: qsTr("Forget it")
                onUsed: {
                    Speech.forget();
                    card.done();
                }
            }
        }

        Flow {
            visible: Speech.phase === "setup"
            width: parent.width
            spacing: 4

            TextKey {
                text: qsTr("Get it")
                chosen: true
                onUsed: Speech.fetch()
            }

            TextKey {
                text: qsTr("Not now")
                onUsed: {
                    Speech.forget();
                    card.done();
                }
            }

            TextKey {
                text: qsTr("Never ask")
                onUsed: {
                    Desk.set("speech", false);
                    Speech.forget();
                    card.done();
                }
            }
        }

        TextKey {
            visible: Speech.phase === "trouble"
            text: qsTr("All right")
            onUsed: Speech.forget()
        }
    }
}
