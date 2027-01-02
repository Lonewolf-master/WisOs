import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.milou as Milou
import Quickshell

// All programs; with the first letter typed, whatever KDE's search finds.
Item {
    id: programs

    // In the Island: only the line to type in, and below it what is found.
    property bool brief: false
    readonly property var all: brief ? [] : [...DesktopEntries.applications.values].filter(one => !one.noDisplay).sort((a, b) => a.name.localeCompare(b.name))
    readonly property var results: engine.item
    property bool up: false
    property int columns: 4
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
        if (!brief)
            Lately.refresh();
    }

    // Things that can be done by typing them stand above the results.
    readonly property var deeds: Lately.find(field.text)
    property int deed: -1

    // Enter takes what stands on top, except when somebody types the name of a program.
    function isProgram(text: string): bool {
        const asked = text.trim().toLowerCase();
        return DesktopEntries.applications.values.some(one => !one.noDisplay && one.name.toLowerCase().split(/\s+/).some((_, i, words) => words.slice(i).join(" ").startsWith(asked)));
    }

    function doDeed(one: var): void {
        done();
        one.act();
    }

    function accept(): void {
        if (!searching)
            start(all[grid.currentIndex]);
        else if (deeds.length && (deed >= 0 || list.count === 0))
            doDeed(deeds[Math.max(0, deed)]);
        else
            open(list.currentIndex);
    }

    function step(by: int): void {
        if (!searching)
            by > 0 ? grid.moveCurrentIndexDown() : grid.moveCurrentIndexUp();
        else if (by < 0 && (deed >= 0 || list.currentIndex <= 0))
            deed = deed < 0 ? deeds.length - 1 : Math.max(0, deed - 1);
        else if (by > 0 && deed >= 0)
            deed = deed + 1 < deeds.length ? deed + 1 : -1;
        else
            by > 0 ? list.incrementCurrentIndex() : list.decrementCurrentIndex();
    }

    function start(program): void {
        if (!program)
            return;
        Lately.note(program.id);
        Actions.start(program.id);
        done();
    }

    function open(row): void {
        // No means that the result only changes the words, such as a hint.
        if (row >= 0 && row < list.count && results.run(results.index(row, 0)))
            done();
    }

    implicitHeight: !brief ? 452 : searching ? 400 : box.height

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
                const first = Lately.find(text)[0];
                programs.deed = first && !first.page && !programs.isProgram(text) ? 0 : -1;
            }
            onAccepted: programs.accept()
            Keys.onDownPressed: programs.step(1)
            Keys.onUpPressed: programs.step(-1)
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

    // One row of what was used lately: programs first, then files.
    Row {
        id: strip

        readonly property var some: {
            if (programs.brief)
                return [];
            const files = Lately.files.slice(0, Math.floor(programs.columns / 2));
            return [...Lately.programs.slice(0, programs.columns - files.length), ...files];
        }

        visible: !programs.searching && some.length > 0
        anchors.top: box.bottom
        anchors.topMargin: 10
        width: parent.width
        height: visible ? 92 : 0

        Repeater {
            model: strip.some

            Item {
                id: late

                required property var modelData
                readonly property bool file: modelData.url !== undefined

                function use(): void {
                    if (file) {
                        programs.done();
                        Actions.folder(modelData.url);
                    } else {
                        programs.start(modelData);
                    }
                }

                width: strip.width / programs.columns
                height: 84
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Lately: %1").arg(modelData.name)
                Accessible.onPressAction: use()

                Rectangle {
                    anchors.fill: parent
                    radius: 12
                    color: over.containsMouse ? Theme.dip : "transparent"
                }

                Kirigami.Icon {
                    y: 8
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 40
                    height: 40
                    source: late.modelData.icon || "application-x-executable"
                    fallback: late.file ? "text-plain" : "application-x-executable"
                }

                Words {
                    y: 54
                    x: 6
                    width: parent.width - 12
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideMiddle
                    text: late.modelData.name
                    font.pixelSize: 13
                }

                MouseArea {
                    id: over

                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: late.use()
                }
            }
        }

        Rectangle {
            parent: strip.parent
            visible: strip.visible
            y: strip.y + strip.height - 3
            width: strip.width
            height: 1
            color: Theme.edge
        }
    }

    GridView {
        id: grid

        visible: !programs.searching && !programs.brief
        anchors.top: strip.bottom
        anchors.topMargin: strip.visible ? 4 : 14
        anchors.bottom: parent.bottom
        width: parent.width
        cellWidth: Math.floor(width / programs.columns)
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
        visible: programs.searching && list.count === 0 && programs.deeds.length === 0
        anchors.top: box.bottom
        anchors.topMargin: 20
        width: parent.width
        wrapMode: Text.Wrap
        text: programs.results?.querying ? qsTr("Searching…") : qsTr("Nothing here is called that. Try fewer letters, or look in Get programs.")
        color: Theme.soft
    }

    component Entry: Rectangle {
        id: line

        property alias text: what.text
        property alias sign: picture.source
        property bool chosen: false
        signal used

        width: programs.width
        height: 40
        radius: 12
        color: chosen || at.containsMouse ? Theme.dip : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.onPressAction: used()

        Sign {
            id: picture

            x: 18
            anchors.verticalCenter: parent.verticalCenter
        }

        Words {
            id: what

            x: 58
            width: parent.width - 70
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: 15
        }

        MouseArea {
            id: at

            anchors.fill: parent
            hoverEnabled: true
            onClicked: line.used()
        }
    }

    Column {
        id: things

        anchors.top: box.bottom
        anchors.topMargin: 8

        Repeater {
            model: programs.deeds

            Entry {
                required property var modelData
                required property int index

                text: modelData.name
                sign: modelData.sign
                chosen: programs.deed === index
                onUsed: programs.doDeed(modelData)
            }
        }
    }

    Entry {
        id: web

        visible: programs.searching
        anchors.bottom: parent.bottom
        text: qsTr("Search the web for “%1” (needs the internet)").arg(field.text.trim())
        sign: "internet-services"
        onUsed: {
            programs.done();
            Actions.searchWeb(field.text.trim());
        }
    }

    ListView {
        id: list

        visible: programs.searching
        anchors.top: things.bottom
        anchors.bottom: web.top
        width: parent.width
        clip: true
        model: programs.results
        // New results come in steps; the first stays chosen.
        onCountChanged: if (currentIndex < 0)
            currentIndex = 0
        highlightMoveDuration: Theme.quick
        highlight: Rectangle {
            radius: 12
            color: programs.deed < 0 ? Theme.dip : "transparent"
        }
        section.property: "category"
        section.delegate: Words {
            required property string section

            leftPadding: 12
            topPadding: 8
            bottomPadding: 4
            // KDE's search calls our store by another name.
            text: section === "Software Center" ? qsTr("Program store") : section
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
