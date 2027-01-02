//@ pragma UseQApplication
//@ pragma AppId wisos-documents
// Wis Documents: read a PDF, find words in it, copy from it and print it.
import QtQuick
import QtQuick.Pdf
import Quickshell
import Quickshell.Io

ShellRoot {
    FloatingWindow {
        id: window

        // "width" follows the window, "page" shows a whole page, "free" is what the user chose.
        property string fits: "width"
        property bool finding: false
        property bool locked: false
        property bool tried: false
        readonly property bool good: paper.status === PdfDocument.Ready

        function fit(): void {
            if (!good || view.width < 50)
                return;
            if (fits === "width")
                view.scaleToWidth(view.width - 24, view.height);
            else if (fits === "page")
                view.scaleToPage(view.width - 24, view.height - 8);
        }

        function zoom(by: real): void {
            fits = "free";
            view.renderScale = Math.max(0.2, Math.min(5, view.renderScale * by));
        }

        function go(page: int): void {
            if (good)
                view.goToPage(Math.max(0, Math.min(paper.pageCount - 1, page)));
        }

        function find(on: bool): void {
            finding = on;
            if (on) {
                what.input.forceActiveFocus();
                what.input.selectAll();
            } else {
                what.text = "";
                view.forceActiveFocus();
            }
        }

        title: Reader.file ? qsTr("%1 · Documents").arg(Reader.name) : qsTr("Documents")
        implicitWidth: 860
        implicitHeight: 720
        minimumSize: Qt.size(520, 400)
        color: Theme.water
        onVisibleChanged: if (!visible)
            Qt.quit()
        onFitsChanged: fit()
        Component.onCompleted: {
            Reader.open(Quickshell.env("WISOS_FILE") || "");
            view.forceActiveFocus();
        }

        Connections {
            target: Reader

            function onFileChanged(): void {
                window.locked = window.tried = false;
                word.text = what.text = "";
                paper.password = "";
            }
        }

        PdfDocument {
            id: paper

            source: Reader.address
            onPasswordRequired: {
                window.locked = true;
                word.input.forceActiveFocus();
            }
            onStatusChanged: if (status === PdfDocument.Ready) {
                window.locked = false;
                word.text = "";
                Qt.callLater(window.fit);
            }
        }

        component Combo: Shortcut {
            enabled: window.good
        }
        Shortcut {
            sequences: ["Ctrl+O"]
            onActivated: Reader.choose()
        }
        Combo {
            sequences: ["Ctrl+F"]
            onActivated: window.find(true)
        }
        Combo {
            sequences: ["Ctrl+P"]
            onActivated: Reader.toPaper()
        }
        Combo {
            sequences: ["Ctrl+C"]
            enabled: window.good && !what.input.activeFocus
            onActivated: view.copySelectionToClipboard()
        }
        Combo {
            sequences: ["Ctrl++", "Ctrl+="]
            onActivated: window.zoom(1.2)
        }
        Combo {
            sequences: ["Ctrl+-"]
            onActivated: window.zoom(1 / 1.2)
        }
        Combo {
            sequences: ["Ctrl+0"]
            onActivated: window.fits = "width"
        }
        Combo {
            sequences: ["PgDown", "Right"]
            enabled: window.good && !what.input.activeFocus && !number.input.activeFocus
            onActivated: window.go(view.currentPage + 1)
        }
        Combo {
            sequences: ["PgUp", "Left"]
            enabled: window.good && !what.input.activeFocus && !number.input.activeFocus
            onActivated: window.go(view.currentPage - 1)
        }
        Combo {
            sequences: ["Ctrl+Home"]
            onActivated: window.go(0)
        }
        Combo {
            sequences: ["Ctrl+End"]
            onActivated: window.go(paper.pageCount - 1)
        }
        Combo {
            sequences: ["F3", "Ctrl+G"]
            onActivated: view.searchForward()
        }
        Combo {
            sequences: ["Escape"]
            enabled: window.finding
            onActivated: window.find(false)
        }

        Item {
            id: head

            x: 12
            y: 10
            width: parent.width - 24
            height: 42

            Row {
                spacing: 4
                visible: window.good

                RoundKey {
                    name: qsTr("The page before")
                    sign: "go-up"
                    enabled: view.currentPage > 0
                    onUsed: window.go(view.currentPage - 1)
                }

                RoundKey {
                    name: qsTr("The next page")
                    sign: "go-down"
                    enabled: view.currentPage < paper.pageCount - 1
                    onUsed: window.go(view.currentPage + 1)
                }

                Field {
                    id: number

                    width: 64
                    anchors.verticalCenter: parent.verticalCenter
                    hint: String(view.currentPage + 1)
                    input.validator: IntValidator {
                        bottom: 1
                    }
                    Accessible.name: qsTr("Go to page")
                    onUsed: {
                        window.go(parseInt(text) - 1);
                        text = "";
                        view.forceActiveFocus();
                    }
                }

                Words {
                    anchors.verticalCenter: parent.verticalCenter
                    leftPadding: 4
                    color: Theme.soft
                    text: qsTr("of %1").arg(paper.pageCount)
                }
            }

            Row {
                anchors.right: parent.right
                spacing: 4

                Repeater {
                    model: window.good ? [["zoom-out", qsTr("Smaller"), () => window.zoom(1 / 1.2)], ["zoom-in", qsTr("Larger"), () => window.zoom(1.2)], [window.fits === "width" ? "zoom-fit-best" : "zoom-fit-width", window.fits === "width" ? qsTr("Show whole pages") : qsTr("As wide as the window"), () => window.fits = window.fits === "width" ? "page" : "width"], ["edit-find", qsTr("Find"), () => window.find(!window.finding)], ["document-print", qsTr("Print"), () => Reader.toPaper()]] : []

                    RoundKey {
                        required property var modelData

                        sign: modelData[0]
                        name: modelData[1]
                        onUsed: modelData[2]()
                    }
                }

                TextKey {
                    text: qsTr("Open")
                    implicitHeight: 40
                    activeFocusOnTab: true
                    Keys.onReturnPressed: used()
                    onUsed: Reader.choose()
                }
            }
        }

        Row {
            id: search

            anchors.top: head.bottom
            anchors.topMargin: visible ? 8 : 0
            x: 12
            height: visible ? 40 : 0
            visible: window.finding
            spacing: 8

            Field {
                id: what

                width: 280
                hint: qsTr("Words in this document")
                onUsed: view.searchForward()
            }

            TextKey {
                text: qsTr("Before")
                implicitHeight: 40
                enabled: what.text !== ""
                onUsed: view.searchBack()
            }

            TextKey {
                text: qsTr("Next")
                implicitHeight: 40
                enabled: what.text !== ""
                onUsed: view.searchForward()
            }

            Words {
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.soft
                text: !what.text ? "" : view.searchModel.count ? qsTr("%1 found").arg(view.searchModel.count) : qsTr("Not found")
            }
        }

        PdfMultiPageView {
            id: view

            anchors.top: search.bottom
            anchors.topMargin: 8
            anchors.bottom: foot.top
            x: 4
            width: parent.width - 8
            clip: true
            visible: window.good
            document: paper
            searchString: what.text
            onWidthChanged: window.fit()
            onHeightChanged: if (window.fits === "page")
                window.fit()
        }

        Column {
            anchors.centerIn: parent
            width: Math.min(360, parent.width - 60)
            spacing: 12
            visible: !window.good

            Words {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                color: window.locked ? Theme.text : Theme.soft
                text: window.locked ? window.tried ? qsTr("That password does not open it. Try again.") : qsTr("This document has a password.") : !Reader.file ? qsTr("Open a PDF to read it here.") : paper.status === PdfDocument.Error ? qsTr("This file cannot be read. It may be damaged, or not be a PDF.") : qsTr("Opening…")
            }

            Field {
                id: word

                visible: window.locked
                width: parent.width
                hint: qsTr("Password")
                input.echoMode: TextInput.Password
                input.inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                onUsed: if (text) {
                    window.tried = true;
                    paper.password = text;
                }
            }
        }

        Words {
            id: foot

            anchors.bottom: parent.bottom
            anchors.bottomMargin: text ? 10 : 4
            x: 16
            width: parent.width - 32
            height: text ? implicitHeight : 0
            color: Theme.soft
            font.pixelSize: 13
            text: Reader.printing ? qsTr("Printing…") : Reader.said
        }

        IpcHandler {
            target: "program"

            // "blank": it is open, but its page is not drawn.
            function state(): string {
                return [Reader.name || "-", window.locked ? "locked" : window.good ? (view.currentPageRenderingStatus === Image.Ready ? "good" : "blank") : paper.status === PdfDocument.Error ? "trouble" : "empty", view.currentPage + 1, paper.pageCount, what.text ? view.searchModel.count : "-", window.fits].join(" ");
            }

            function page(number: int): void {
                window.go(number - 1);
            }

            function find(text: string): void {
                window.find(true);
                what.text = text;
            }

            function unlock(text: string): void {
                paper.password = text;
            }
        }
    }
}
