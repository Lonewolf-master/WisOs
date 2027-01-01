import QtQuick

// All widgets, by group, in the look and colour the user picks. A click adds one.
Item {
    id: gallery

    property bool up: false
    property string group: "All"
    property string look: "Surface"
    property string colour: "Own"
    readonly property var shown: Widgets.names.filter(one => group === "All" || one.group === group)

    signal done

    component Choice: Flow {
        id: choice

        required property var all
        required property string now
        signal chosen(string what)

        width: parent.width
        spacing: 4

        Repeater {
            model: choice.all

            Rectangle {
                id: one

                required property string modelData
                readonly property bool used: modelData === choice.now

                width: word.implicitWidth + 20
                height: 30
                radius: 15
                color: used ? Theme.accent : Theme.dip
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData
                Accessible.checked: used
                Accessible.onPressAction: choice.chosen(modelData)

                Words {
                    id: word

                    anchors.centerIn: parent
                    text: one.modelData
                    color: one.used ? Theme.water : Theme.text
                    font.pixelSize: 13
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: choice.chosen(one.modelData)
                }
            }
        }
    }

    implicitHeight: 540

    Column {
        id: top

        width: parent.width
        spacing: 8

        Words {
            text: qsTr("Widgets")
            font.pixelSize: 19
            font.bold: true
        }

        Choice {
            all: Widgets.groups
            now: gallery.group
            onChosen: what => gallery.group = what
        }

        Choice {
            all: Widgets.looks
            now: gallery.look
            onChosen: what => gallery.look = what
        }

        Choice {
            all: Widgets.colours
            now: gallery.colour
            onChosen: what => gallery.colour = what
        }

        // What goes to the internet is said before the first one is added.
        Column {
            visible: gallery.group === "News"
            width: parent.width
            spacing: 6

            Said {
                text: qsTr("A news widget asks these sites once an hour, and they see the address of this PC: Global Voices, Hacker News, Hugging Face, The Conversation and NASA.")
            }

            Repeater {
                model: News.own

                Item {
                    id: feed

                    required property string modelData

                    width: parent.width
                    height: 30

                    Words {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 90
                        text: feed.modelData
                        font.pixelSize: 12
                    }

                    TextKey {
                        anchors.right: parent.right
                        text: qsTr("Remove")
                        onUsed: News.setOwn(News.own.filter(one => one !== feed.modelData))
                    }
                }
            }

            Field {
                id: address

                visible: News.own.length < 6
                width: parent.width
                hint: qsTr("Your own feed: https://…  then Enter")
                onUsed: {
                    if (!text.trim())
                        return;
                    News.setOwn([...News.own, text.trim()]);
                    text = "";
                }
            }

            Said {
                visible: text
                text: News.trouble
                color: Theme.sun
            }
        }
    }

    component Said: Words {
        width: parent.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 12
    }

    Flickable {
        anchors.top: top.bottom
        anchors.topMargin: 14
        anchors.bottom: parent.bottom
        width: parent.width
        contentHeight: all.height
        clip: true

        Flow {
            id: all

            width: parent.width
            spacing: 12

            Repeater {
                // Only drawn while somebody looks.
                model: gallery.up ? gallery.shown : []

                Rectangle {
                    id: one

                    required property var modelData

                    width: picture.width * picture.scale
                    height: picture.height * picture.scale + 22
                    color: "transparent"
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Add %1").arg(modelData.name)
                    Accessible.onPressAction: Widgets.add(modelData.name, gallery.look, gallery.colour)

                    // White drawings without a ground need something behind them.
                    Rectangle {
                        visible: gallery.look === "Clear"
                        width: parent.width
                        height: parent.height - 22
                        radius: 18
                        color: "#35506b"
                    }

                    Widget {
                        id: picture

                        transformOrigin: Item.TopLeft
                        scale: Math.min(0.75, gallery.width / width)
                        live: false
                        name: one.modelData.name
                        look: gallery.look
                        colour: gallery.colour
                    }

                    Words {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        text: one.modelData.name
                        color: Theme.soft
                        font.pixelSize: 12
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            Widgets.add(one.modelData.name, gallery.look, gallery.colour);
                            gallery.done();
                        }
                    }
                }
            }
        }
    }
}
