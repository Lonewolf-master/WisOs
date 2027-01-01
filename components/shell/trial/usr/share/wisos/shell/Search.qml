import QtQuick
import Quickshell
import Quickshell.Wayland
import org.kde.kirigami as Kirigami
import org.kde.milou as Milou

// Wis Search: programs, files, settings, sums and units in one place. KDE's own
// search finds them; this is only the window. Made when it is opened, so it takes
// no memory before.
PanelWindow {
    id: search

    readonly property int line: 48
    readonly property string titles: {
        const names = [];
        for (let i = 0; i < list.count; i++)
            names.push(results.data(results.index(i, 0), Qt.DisplayRole));
        return names.join("\n");
    }

    signal closed

    function open(row): void {
        if (row < 0 || row >= list.count)
            return;
        // No means that the result only changes the words, such as a hint.
        if (results.run(results.index(row, 0)))
            closed();
    }

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "wisos-search"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Milou.ResultsModel {
        id: results

        limit: 20
        queryString: field.text
        onQueryStringChangeRequested: (words, place) => {
            field.text = words;
            field.cursorPosition = place;
        }
    }

    // A click outside closes it.
    MouseArea {
        anchors.fill: parent
        onClicked: search.closed()
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.18)
        width: Math.min(620, parent.width - 40)
        height: box.height + (field.text ? Math.min(Math.max(list.contentHeight, search.line), parent.height * 0.6) + 12 : 0)
        radius: Theme.radius
        color: Theme.dark ? "#f0141821" : "#f0f4f6fb"
        border.color: Theme.edge
        border.width: 1

        // Clicks beside a result do not close it.
        MouseArea {
            anchors.fill: parent
        }

        Item {
            id: box

            width: parent.width
            height: 56

            Kirigami.Icon {
                id: glass

                anchors.left: parent.left
                anchors.leftMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                source: "search"
            }

            TextInput {
                id: field

                anchors.left: glass.right
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.text
                font.pixelSize: 18
                focus: true
                clip: true
                Accessible.role: Accessible.EditableText
                Accessible.name: hint.text
                onTextChanged: list.currentIndex = 0
                onAccepted: search.open(list.currentIndex)
                Keys.onEscapePressed: search.closed()
                Keys.onDownPressed: list.incrementCurrentIndex()
                Keys.onUpPressed: list.decrementCurrentIndex()

                Text {
                    id: hint

                    visible: !field.text
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Search programs, files and settings, or calculate")
                    color: Theme.text
                    opacity: 0.5
                    font: field.font
                }
            }
        }

        Text {
            visible: field.text && list.count === 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: box.height + 12
            text: results.querying ? qsTr("Searching…") : qsTr("Nothing found")
            color: Theme.text
            font.pixelSize: 14
        }

        ListView {
            id: list

            visible: field.text
            anchors.top: box.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 8
            anchors.topMargin: 0
            clip: true
            model: results
            // New results come in steps; the first stays chosen.
            onCountChanged: if (currentIndex < 0)
                currentIndex = 0
            highlightMoveDuration: Theme.quick
            highlight: Rectangle {
                radius: 12
                color: Theme.accent
                opacity: 0.25
            }
            section.property: "category"
            section.delegate: Text {
                required property string section

                leftPadding: 12
                topPadding: 8
                bottomPadding: 4
                text: section
                textFormat: Text.PlainText
                color: Theme.text
                opacity: 0.6
                font.pixelSize: 12
                font.bold: true
            }

            delegate: Item {
                id: result

                required property int index
                required property var model

                width: list.width
                height: search.line
                Accessible.role: Accessible.Button
                Accessible.name: [model.display, model.subtext, model.category].filter(text => text).join(", ")
                Accessible.onPressAction: search.open(index)

                Kirigami.Icon {
                    id: picture

                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    source: result.model.decoration
                }

                Column {
                    anchors.left: picture.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: result.model.display
                        textFormat: Text.PlainText
                        color: Theme.text
                        font.pixelSize: 14
                    }

                    Text {
                        visible: text
                        width: parent.width
                        elide: Text.ElideMiddle
                        text: result.model.subtext ?? ""
                        textFormat: Text.PlainText
                        color: Theme.text
                        opacity: 0.6
                        font.pixelSize: 11
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: list.currentIndex = result.index
                    onClicked: search.open(result.index)
                }
            }
        }
    }

    Component.onCompleted: field.forceActiveFocus()
}
