import QtQuick

// Quiet for a while. Messages wait in the list; urgent ones still come.
Column {
    id: calm

    signal done

    function until(minutes: int): void {
        Notices.focus(Date.now() + minutes * 60000);
        done();
    }

    spacing: 8

    Words {
        text: qsTr("Focus")
        font.pixelSize: 19
        font.bold: true
    }

    Words {
        width: parent.width
        wrapMode: Text.Wrap
        text: !Notices.quiet ? qsTr("Messages wait until you are done. Urgent ones still come.") : Notices.until ? qsTr("Quiet until %1.").arg(new Date(Notices.until).toLocaleTimeString(Qt.locale(), Locale.ShortFormat)) : qsTr("Quiet until you end it.")
        color: Theme.soft
    }

    Flow {
        width: parent.width
        spacing: 4

        Repeater {
            model: [25, 45, 60, 120]

            TextKey {
                required property int modelData

                text: modelData < 60 ? qsTr("%1 minutes").arg(modelData) : modelData === 60 ? qsTr("1 hour") : qsTr("%1 hours").arg(modelData / 60)
                onUsed: calm.until(modelData)
            }
        }

        TextKey {
            text: qsTr("Until tomorrow at 7")
            onUsed: {
                const end = new Date();
                // After midnight "tomorrow" is this morning.
                if (end.getHours() >= 5)
                    end.setDate(end.getDate() + 1);
                end.setHours(7, 0, 0, 0);
                Notices.focus(end.getTime());
                calm.done();
            }
        }

        TextKey {
            visible: Notices.quiet
            text: qsTr("End now")
            onUsed: {
                Notices.quiet = false;
                calm.done();
            }
        }
    }
}
