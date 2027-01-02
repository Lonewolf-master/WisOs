import QtQuick
import org.kde.kirigami as Kirigami

// What is known of the chosen file: labels, the colour of a folder, sending it.
Flickable {
    id: details

    property string url: ""
    property var model: null
    property var chosen: () => []
    readonly property var about: Places.about

    contentHeight: all.height + 32
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    component Dot: Rectangle {
        id: dot

        property string name: ""
        property bool on: false
        signal used

        width: 26
        height: 26
        radius: 13
        border.width: on ? 3 : 1
        border.color: on ? Theme.text : Theme.edge
        Accessible.role: Accessible.CheckBox
        Accessible.name: name
        Accessible.checked: on
        Accessible.onPressAction: used()

        MouseArea {
            anchors.fill: parent
            onClicked: dot.used()
        }
    }

    component Head: Words {
        width: parent?.width ?? 0
        color: Theme.soft
        font.pixelSize: 12
        topPadding: 8
    }

    Column {
        id: all

        x: 16
        y: 16
        width: parent.width - 32
        spacing: 8

        Words {
            visible: details.model === null
            width: parent.width
            wrapMode: Text.Wrap
            text: qsTr("Choose a file to see more about it.")
            color: Theme.soft
        }

        Kirigami.Icon {
            visible: details.model !== null
            anchors.horizontalCenter: parent.horizontalCenter
            width: 96
            height: 96
            source: details.model?.decoration ?? ""
        }

        Words {
            visible: details.model !== null
            width: parent.width
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            text: details.model?.display ?? ""
            font.bold: true
        }

        Words {
            visible: text
            width: parent.width
            wrapMode: Text.Wrap
            text: {
                const one = details.about;
                if (!one || !details.model)
                    return "";
                if (one.trouble)
                    return one.trouble === "gone" ? qsTr("It is no longer there.") : qsTr("You may not look inside.");
                return [details.model.type, one.count >= 0 ? qsTr("%1 inside").arg(one.count) : Places.size(one.size), qsTr("Changed %1").arg(new Date(one.changed).toLocaleString(Qt.locale(), Locale.ShortFormat)), one.link ? qsTr("Leads to %1").arg(one.link) : "", one.writable ? "" : qsTr("You can read it, not change it.")].filter(text => text).join("\n");
            }
            color: Theme.soft
            font.pixelSize: 13
        }

        Head {
            visible: labels.visible
            text: qsTr("Labels")
        }

        Flow {
            id: labels

            visible: details.model !== null && !!details.about && !details.about.trouble
            width: parent.width
            spacing: 6

            Repeater {
                model: Places.labels

                Dot {
                    required property var modelData

                    name: Places.names[modelData[0]]
                    color: modelData[1]
                    on: details.about?.labels?.includes(modelData[0]) ?? false
                    onUsed: Places.label(details.url, modelData[0], !on)
                }
            }
        }

        Head {
            visible: colours.visible
            text: qsTr("Colour of the folder")
        }

        Flow {
            id: colours

            visible: labels.visible && details.about?.kind === "inode/directory" && details.about.writable
            width: parent.width
            spacing: 6

            Repeater {
                model: Places.colours

                Dot {
                    required property var modelData

                    name: modelData[0]
                    color: modelData[1] || Theme.dip
                    on: (details.about?.colour || "none") === modelData[0]
                    onUsed: Places.colour(details.url, modelData[0])
                }
            }
        }

        Head {
            visible: labels.visible && Quick.near.length > 0
            text: qsTr("Send to")
        }

        Repeater {
            model: labels.visible ? Quick.near : []

            TextKey {
                required property var modelData

                text: modelData.name
                onUsed: Places.send(modelData, details.chosen())
            }
        }

        Words {
            visible: text
            width: parent.width
            wrapMode: Text.Wrap
            text: Places.trouble
            color: Theme.sun
        }
    }
}
