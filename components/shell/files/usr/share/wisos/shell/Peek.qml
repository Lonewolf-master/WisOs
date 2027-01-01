import QtQuick
import org.kde.kirigami as Kirigami

// A look at a file without opening its program. The space bar opens and closes it.
Rectangle {
    id: peek

    property string url: ""
    property var model: null
    readonly property var about: Places.about
    readonly property bool photo: /^image\/(png|jpe?g|gif|webp|svg|avif|bmp)/.test(about?.kind ?? "")
    readonly property bool sound: /^audio\//.test(about?.kind ?? "")
    readonly property bool film: /^video\//.test(about?.kind ?? "")
    signal done
    signal step(int by)

    color: Qt.alpha(Theme.water, 0.97)
    radius: 20
    border.color: Theme.edge
    border.width: 1
    Accessible.role: Accessible.Dialog
    Accessible.name: title.text
    Keys.onPressed: event => {
        event.accepted = true;
        if ([Qt.Key_Escape, Qt.Key_Space].includes(event.key))
            done();
        else if ([Qt.Key_Right, Qt.Key_Down].includes(event.key))
            step(1);
        else if ([Qt.Key_Left, Qt.Key_Up].includes(event.key))
            step(-1);
        else
            event.accepted = false;
    }

    MouseArea {
        anchors.fill: parent
    }

    Words {
        id: title

        x: 22
        y: 16
        width: parent.width - 180
        text: peek.model?.display ?? ""
        font.pixelSize: 18
        font.bold: true
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: 10
        spacing: 2

        TextKey {
            text: qsTr("Open")
            onUsed: {
                Places.open(peek.url);
                peek.done();
            }
        }

        TextKey {
            text: "×"
            Accessible.name: qsTr("Close")
            onUsed: peek.done()
        }
    }

    Item {
        id: room

        anchors.fill: parent
        anchors.margins: 22
        anchors.topMargin: 60
        anchors.bottomMargin: 50

        Image {
            id: photo

            visible: peek.photo && status !== Image.Error
            anchors.fill: parent
            source: peek.photo ? peek.url : ""
            asynchronous: true
            autoTransform: true
            fillMode: Image.PreserveAspectFit
            // Only as large as it is shown: a big photo would take hundreds of MB.
            sourceSize: Qt.size(1600, 1600)
        }

        Flickable {
            visible: text.text
            anchors.fill: parent
            contentHeight: text.height
            clip: true

            Text {
                id: text

                width: parent.width
                text: peek.about?.text ?? ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: Theme.text
                font.family: "monospace"
                font.pixelSize: 13
            }
        }

        // Made only for a film or a song: the player takes memory. Another file gets a new one.
        Loader {
            id: media

            readonly property string wanted: peek.visible && (peek.sound || peek.film) ? peek.url : ""

            anchors.fill: parent
            onWantedChanged: {
                source = "";
                if (wanted)
                    setSource(Qt.resolvedUrl("PeekMedia.qml"), {
                        url: wanted,
                        film: peek.film
                    });
            }
        }

        Kirigami.Icon {
            visible: !photo.visible && !text.text && !(media.item?.drawn ?? false)
            anchors.centerIn: parent
            width: Math.min(256, parent.height)
            height: width
            source: peek.model?.decoration ?? "unknown"
        }
    }

    Words {
        x: 22
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        width: parent.width - 44
        text: !peek.about || peek.about.trouble ? "" : [peek.about.count >= 0 ? qsTr("%1 inside").arg(peek.about.count) : Places.size(peek.about.size), new Date(peek.about.changed).toLocaleString(Qt.locale(), Locale.ShortFormat)].join("   ")
        color: Theme.soft
    }
}
