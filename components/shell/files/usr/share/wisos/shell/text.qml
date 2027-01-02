//@ pragma UseQApplication
//@ pragma AppId wisos-text
// Wis Text: for plain texts and programs. What is not saved is kept by itself.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    FloatingWindow {
        id: window

        property bool finding: false
        property bool wrap: true
        property int size: 15
        property string said: ""
        // The page somebody wants to close although it is not saved.
        property var leaving: null
        property bool going: false
        readonly property var sheet: {
            for (let i = 0; i < sheets.count; i++)
                if (sheets.itemAt(i)?.page === Scribe.page)
                    return sheets.itemAt(i);
            return null;
        }

        function save(): void {
            const one = Scribe.page;
            if (!one || !sheet)
                return;
            Scribe.trouble = "";
            if (one.path && !one.locked)
                Scribe.save(one, sheet.whole(), one.path, false);
            else
                Scribe.saveAs(one, sheet.whole());
        }

        function close(one: var): void {
            if (one.dirty)
                leaving = one;
            else
                Scribe.close(one);
        }

        function bigger(by: int): void {
            size = Math.max(10, Math.min(40, size + by));
        }

        title: qsTr("%1 · Text").arg((Scribe.page?.dirty ? "• " : "") + (Scribe.page?.name ?? ""))
        implicitWidth: 860
        implicitHeight: 640
        minimumSize: Qt.size(480, 340)
        color: Theme.water
        // The last words are kept before the program ends.
        onVisibleChanged: if (!visible) {
            for (let i = 0; i < sheets.count; i++) {
                const one = sheets.itemAt(i);
                if (one)
                    Scribe.guard(one.page, one.whole());
            }
            going = true;
        }

        Timer {
            interval: 50
            running: window.going
            repeat: true
            onTriggered: if (Scribe.idle)
                Qt.quit()
        }

        Connections {
            target: Scribe

            function onPageChanged(): void {
                window.leaving = null;
                window.said = "";
                Qt.callLater(() => window.sheet?.input.forceActiveFocus());
            }
        }

        component Key: Shortcut {
            property string keys
            sequences: [keys]
        }

        Key {
            keys: "Ctrl+S"
            onActivated: window.save()
        }
        Key {
            keys: "Ctrl+Shift+S"
            onActivated: Scribe.saveAs(Scribe.page, window.sheet.whole())
        }
        Key {
            keys: "Ctrl+O"
            onActivated: Scribe.choose()
        }
        Key {
            keys: "Ctrl+N"
            onActivated: Scribe.add({})
        }
        Key {
            keys: "Ctrl+W"
            onActivated: window.close(Scribe.page)
        }
        Key {
            keys: "Ctrl+F"
            onActivated: {
                window.finding = true;
                if (window.sheet?.input.selectedText)
                    what.text = window.sheet.input.selectedText;
                what.input.forceActiveFocus();
                what.input.selectAll();
            }
        }
        Key {
            keys: "Ctrl++"
            onActivated: window.bigger(1)
        }
        Key {
            keys: "Ctrl+-"
            onActivated: window.bigger(-1)
        }
        Key {
            keys: "Escape"
            onActivated: {
                window.finding = false;
                window.leaving = null;
                window.sheet?.input.forceActiveFocus();
            }
        }

        Item {
            id: bar

            width: parent.width
            height: 54

            ListView {
                id: names

                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.right: does.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                height: 36
                orientation: ListView.Horizontal
                spacing: 4
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel {
                    values: Scribe.pages
                }

                delegate: Rectangle {
                    id: tab

                    required property var modelData
                    readonly property bool now: Scribe.page === modelData

                    width: Math.min(220, label.implicitWidth + 50)
                    height: 36
                    radius: Theme.horizon ? 18 : 10
                    color: now ? Theme.dip : "transparent"
                    Accessible.role: Accessible.PageTab
                    Accessible.name: label.text
                    Accessible.onPressAction: Scribe.page = modelData

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: mouse => mouse.button === Qt.MiddleButton ? window.close(tab.modelData) : Scribe.page = tab.modelData
                    }

                    Words {
                        id: label

                        x: 14
                        width: parent.width - 46
                        anchors.verticalCenter: parent.verticalCenter
                        text: (tab.modelData.dirty ? "• " : "") + tab.modelData.name
                        font.bold: tab.now
                    }

                    TextKey {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32
                        text: "×"
                        Accessible.name: qsTr("Close %1").arg(tab.modelData.name)
                        onUsed: window.close(tab.modelData)
                    }
                }
            }

            Row {
                id: does

                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                TextKey {
                    text: qsTr("New")
                    onUsed: Scribe.add({})
                }
                TextKey {
                    text: qsTr("Open")
                    onUsed: Scribe.choose()
                }
                TextKey {
                    text: qsTr("Find")
                    chosen: window.finding
                    onUsed: {
                        window.finding = !window.finding;
                        if (window.finding)
                            what.input.forceActiveFocus();
                    }
                }
                TextKey {
                    text: qsTr("Save")
                    enabled: Scribe.page?.dirty ?? false
                    chosen: enabled
                    onUsed: window.save()
                }
            }
        }

        // A question, or words to look for.
        Rectangle {
            id: ask

            readonly property bool up: window.leaving !== null || (Scribe.page?.clash ?? false)

            anchors.top: bar.bottom
            width: parent.width
            height: up ? 52 : window.finding ? 52 : 0
            visible: height > 0
            color: Theme.dip

            Words {
                visible: ask.up
                x: 20
                width: parent.width - answers.width - 40
                anchors.verticalCenter: parent.verticalCenter
                text: window.leaving ? qsTr("“%1” is not saved.").arg(window.leaving.name) : qsTr("Somebody else changed this file meanwhile.")
            }

            Row {
                id: answers

                visible: ask.up
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                TextKey {
                    visible: window.leaving !== null
                    text: qsTr("Go on writing")
                    chosen: true
                    onUsed: window.leaving = null
                }
                TextKey {
                    visible: window.leaving !== null
                    text: qsTr("Throw away my changes")
                    onUsed: {
                        const one = window.leaving;
                        window.leaving = null;
                        Scribe.close(one);
                    }
                }
                TextKey {
                    visible: window.leaving === null
                    text: qsTr("Save mine as another file")
                    chosen: true
                    onUsed: Scribe.saveAs(Scribe.page, window.sheet.whole())
                }
                TextKey {
                    visible: window.leaving === null
                    text: qsTr("Save over it")
                    onUsed: Scribe.save(Scribe.page, window.sheet.whole(), Scribe.page.path, true)
                }
                TextKey {
                    visible: window.leaving === null
                    text: qsTr("Take the other one")
                    onUsed: Scribe.takeTheirs(Scribe.page)
                }
            }

            Row {
                visible: !ask.up
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Field {
                    id: what

                    width: Math.min(230, window.width * 0.24)
                    hint: qsTr("Find")
                    onUsed: window.said = window.sheet.find(text, true) ? "" : qsTr("Not there.")
                }
                TextKey {
                    text: "↑"
                    Accessible.name: qsTr("The one before")
                    onUsed: window.said = window.sheet.find(what.text, false) ? "" : qsTr("Not there.")
                }
                TextKey {
                    text: "↓"
                    Accessible.name: qsTr("The next one")
                    onUsed: window.said = window.sheet.find(what.text, true) ? "" : qsTr("Not there.")
                }
                Field {
                    id: by

                    width: what.width
                    hint: qsTr("Put instead")
                    onUsed: window.sheet.replaceOne(what.text, text)
                }
                TextKey {
                    text: qsTr("This one")
                    enabled: what.text !== "" && !Scribe.page?.locked
                    onUsed: window.sheet.replaceOne(what.text, by.text)
                }
                TextKey {
                    text: qsTr("All")
                    enabled: what.text !== "" && !Scribe.page?.locked
                    onUsed: window.said = qsTr("%1 replaced.").arg(window.sheet.replaceEvery(what.text, by.text))
                }
            }
        }

        Item {
            anchors.top: ask.bottom
            anchors.topMargin: 6
            anchors.bottom: foot.top
            width: parent.width

            Repeater {
                id: sheets

                model: ScriptModel {
                    values: Scribe.pages
                }

                TextPage {
                    required property var modelData

                    page: modelData
                    anchors.fill: parent
                    visible: Scribe.page === modelData
                    wrap: window.wrap
                    size: window.size
                }
            }
        }

        Item {
            id: foot

            anchors.bottom: parent.bottom
            width: parent.width
            height: 38

            Words {
                x: 20
                width: parent.width - more.width - 40
                anchors.verticalCenter: parent.verticalCenter
                text: {
                    const one = Scribe.page;
                    if (Scribe.trouble || window.said)
                        return Scribe.trouble || window.said;
                    if (!one || !window.sheet)
                        return "";
                    return [one.locked ? qsTr("You may only read this file") : one.dirty ? qsTr("Not saved, but kept") : one.path ? qsTr("Saved") : "", qsTr("Line %1 of %2").arg(window.sheet.lineAt(window.sheet.input.cursorPosition) + 1).arg(window.sheet.starts.length), qsTr("%1 words").arg(window.sheet.words)].filter(text => text).join("   ");
                }
                color: Scribe.trouble ? Theme.sun : Theme.soft
                font.pixelSize: 12
            }

            Row {
                id: more

                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter

                TextKey {
                    text: qsTr("Long lines")
                    chosen: !window.wrap
                    Accessible.name: qsTr("Do not break long lines")
                    onUsed: window.wrap = !window.wrap
                }
                TextKey {
                    text: "A−"
                    Accessible.name: qsTr("Smaller letters")
                    onUsed: window.bigger(-1)
                }
                TextKey {
                    text: "A+"
                    Accessible.name: qsTr("Larger letters")
                    onUsed: window.bigger(1)
                }
            }
        }

        IpcHandler {
            target: "program"

            function open(path: string): void {
                if (path)
                    Scribe.open(path);
            }

            function write(text: string): void {
                window.sheet.input.insert(window.sheet.input.length, text);
            }

            function save(): void {
                window.save();
            }

            function find(words: string): void {
                window.finding = true;
                what.text = words;
                window.sheet.find(words, true);
            }

            function state(): string {
                const one = Scribe.page;
                return `${Scribe.pages.length} ${one?.name} ${one?.dirty ? "changed" : "saved"} ${one?.clash ? "clash" : "calm"} ${window.sheet?.starts.length} ${window.sheet?.kind || "-"}`;
            }
        }
    }
}
