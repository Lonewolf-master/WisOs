import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.milou as Milou
import Quickshell

// All programs; with the first letter typed, whatever KDE's search finds.
Item {
    id: programs

    readonly property var all: [...DesktopEntries.applications.values].filter(one => !one.noDisplay).sort((a, b) => a.name.localeCompare(b.name))
    readonly property var results: engine.item
    property bool up: false
    readonly property bool searching: field.text.trim() !== ""
    readonly property string titles: {
        const names = [];
        for (let i = 0; i < list.count; i++)
            names.push(results.data(results.index(i, 0), Qt.DisplayRole));
        return names.join("\n");
    }

    signal done

    function begin(): void {
        field.text = "";
        grid.currentIndex = 0;
        field.forceActiveFocus();
    }

    function start(program): void {
        if (!program)
            return;
        // KDE starts it on its own, so it does not end together with the shell.
        Quickshell.execDetached(["kstart", "--application", program.id]);
        done();
    }

    function open(row): void {
        // No means that the result only changes the words, such as a hint.
        if (row >= 0 && row < list.count && results.run(results.index(row, 0)))
            done();
    }

    implicitHeight: 452

    // KDE's search is only made when somebody searches, and goes again soon after.
    Timer {
        interval: 20000
        running: !programs.up && engine.active
        onTriggered: {
            field.text = "";
            engine.active = false;
            gc();
        }
    }

    Loader {
        id: engine

        active: false
        sourceComponent: Milou.ResultsModel {
            limit: 20
            queryString: field.text
            onQueryStringChangeRequested: (words, place) => {
                field.text = words;
                field.cursorPosition = place;
            }
        }
    }

    Rectangle {
        id: box

        width: parent.width
        height: 46
        radius: 12
        color: Theme.dip
        border.color: Theme.sun
        border.width: field.activeFocus ? 2 : 0

        TextInput {
            id: field

            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text
            font.family: Theme.letters
            font.pixelSize: 18
            clip: true
            Accessible.role: Accessible.EditableText
            Accessible.name: hint.text
            onTextChanged: {
                if (programs.searching)
                    engine.active = true;
                list.currentIndex = 0;
            }
            onAccepted: programs.searching ? programs.open(list.currentIndex) : programs.start(programs.all[grid.currentIndex])
            Keys.onDownPressed: programs.searching ? list.incrementCurrentIndex() : grid.moveCurrentIndexDown()
            Keys.onUpPressed: programs.searching ? list.decrementCurrentIndex() : grid.moveCurrentIndexUp()
            Keys.onLeftPressed: event => {
                event.accepted = !programs.searching;
                if (!programs.searching)
                    grid.moveCurrentIndexLeft();
            }
            Keys.onRightPressed: event => {
                event.accepted = !programs.searching;
                if (!programs.searching)
                    grid.moveCurrentIndexRight();
            }

            Words {
                id: hint

                visible: !field.text
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                text: qsTr("Find a program, a file, a setting, or type 12 * 7")
                color: Theme.soft
                font.pixelSize: 18
            }
        }
    }

    GridView {
        id: grid

        visible: !programs.searching
        anchors.top: box.bottom
        anchors.topMargin: 14
        anchors.bottom: parent.bottom
        width: parent.width
        cellWidth: Math.floor(width / 4)
        cellHeight: 96
        clip: true
        model: programs.all
        highlightMoveDuration: Theme.quick
        highlight: Rectangle {
            radius: 12
            color: Theme.dip
        }

        delegate: Item {
            id: program

            required property int index
            required property var modelData

            width: grid.cellWidth
            height: grid.cellHeight
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name
            Accessible.onPressAction: programs.start(modelData)

            Kirigami.Icon {
                id: picture

                y: 10
                anchors.horizontalCenter: parent.horizontalCenter
                width: 44
                height: 44
                source: program.modelData.icon || "application-x-executable"
            }

            Words {
                anchors.top: picture.bottom
                anchors.topMargin: 6
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 12
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 2
                lineHeight: 0.9
                text: program.modelData.name
                font.pixelSize: 13
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onPositionChanged: grid.currentIndex = program.index
                onClicked: programs.start(program.modelData)
            }
        }
    }

    Words {
        visible: programs.searching && list.count === 0
        anchors.top: box.bottom
        anchors.topMargin: 20
        width: parent.width
        wrapMode: Text.Wrap
        text: programs.results?.querying ? qsTr("Searching…") : qsTr("Nothing here is called that. Try fewer letters, or look in Get programs.")
        color: Theme.soft
    }

    ListView {
        id: list

        visible: programs.searching
        anchors.top: box.bottom
        anchors.topMargin: 8
        anchors.bottom: parent.bottom
        width: parent.width
        clip: true
        model: programs.results
        // New results come in steps; the first stays chosen.
        onCountChanged: if (currentIndex < 0)
            currentIndex = 0
        highlightMoveDuration: Theme.quick
        highlight: Rectangle {
            radius: 12
            color: Theme.dip
        }
        section.property: "category"
        section.delegate: Words {
            required property string section

            leftPadding: 12
            topPadding: 8
            bottomPadding: 4
            text: section
            color: Theme.soft
            font.pixelSize: 13
        }

        delegate: Item {
            id: result

            required property int index
            required property var model

            width: list.width
            height: 48
            Accessible.role: Accessible.Button
            Accessible.name: [model.display, model.subtext, model.category].filter(text => text).join(", ")
            Accessible.onPressAction: programs.open(index)

            Kirigami.Icon {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 32
                height: 32
                source: result.model.decoration
            }

            Column {
                x: 58
                width: parent.width - 70
                anchors.verticalCenter: parent.verticalCenter

                Words {
                    width: parent.width
                    text: result.model.display ?? ""
                    font.pixelSize: 15
                }

                Words {
                    visible: text
                    width: parent.width
                    elide: Text.ElideMiddle
                    text: result.model.subtext ?? ""
                    color: Theme.soft
                    font.pixelSize: 12
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onPositionChanged: list.currentIndex = result.index
                onClicked: programs.open(result.index)
            }
        }
    }
}
