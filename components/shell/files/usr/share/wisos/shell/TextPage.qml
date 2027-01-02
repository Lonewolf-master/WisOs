import QtQuick
// Under its own name: it also has a "Theme", which once hid ours and made all letters black.
import org.kde.syntaxhighlighting as Syntax
import org.wisos.engine

// One text to write in, with the numbers of its lines.
Item {
    id: sheet

    required property var page
    property bool wrap: true
    property int size: 15
    property alias input: edit
    property var starts: [0]
    property int words: 0
    readonly property string kind: Syntax.Repository.definitionForFileName(page.name).name
    // Programs and tables need letters of the same width.
    readonly property bool code: kind !== "" && !["None", "Normal", "Markdown"].includes(kind)

    function whole(): string {
        return reader.of(edit.textDocument);
    }

    function count(): void {
        const text = whole();
        const found = [0];
        for (let at = text.indexOf("\n"); at >= 0; at = text.indexOf("\n", at + 1))
            found.push(at + 1);
        starts = found;
        words = text.length > 2000000 ? 0 : (text.match(/[^\s]+/g) ?? []).length;
    }

    function lineAt(place: int): int {
        let low = 0, high = starts.length - 1;
        while (low < high) {
            const middle = Math.ceil((low + high) / 2);
            if (starts[middle] <= place)
                low = middle;
            else
                high = middle - 1;
        }
        return low;
    }

    function goToLine(line: int): void {
        edit.cursorPosition = starts[Math.max(0, Math.min(starts.length, line) - 1)];
        edit.forceActiveFocus();
    }

    // From the cursor on, and round again from the other end.
    function find(what: string, forward: bool): bool {
        if (!what)
            return false;
        const text = whole();
        const look = new RegExp(what.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), "giu");
        const from = forward ? edit.selectionEnd : edit.selectionStart;
        let chosen = null, begin = null, end = null, hit;
        while ((hit = look.exec(text)) !== null) {
            const one = [hit.index, hit.index + hit[0].length];
            begin = begin ?? one;
            end = one;
            if (forward && !chosen && one[0] >= from)
                chosen = one;
            if (!forward && one[1] <= from)
                chosen = one;
        }
        chosen = chosen ?? (forward ? begin : end);
        if (!chosen)
            return false;
        edit.select(chosen[0], chosen[1]);
        return true;
    }

    function replaceOne(what: string, by: string): void {
        if (edit.selectedText.toLowerCase() === what.toLowerCase() && what) {
            const at = edit.selectionStart;
            edit.remove(at, edit.selectionEnd);
            edit.insert(at, by);
            edit.cursorPosition = at + by.length;
        }
        find(what, true);
    }

    function replaceEvery(what: string, by: string): int {
        if (!what)
            return 0;
        let times = 0;
        const new_ = whole().replace(new RegExp(what.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), "giu"), () => {
            times++;
            return by;
        });
        if (times) {
            edit.remove(0, edit.length);
            edit.insert(0, new_);
        }
        return times;
    }

    Component.onCompleted: {
        edit.text = page.first;
        edit.ready = true;
        edit.cursorPosition = 0;
        count();
    }

    WholeText {
        id: reader
    }

    // A pause in writing is the time to count and to keep.
    Timer {
        id: pause

        interval: 1200
        onTriggered: Scribe.guard(sheet.page, sheet.whole())
    }

    Timer {
        id: soon

        interval: edit.length > 200000 ? 600 : 30
        onTriggered: sheet.count()
    }

    Loader {
        // Colours for a very long text would take seconds.
        active: sheet.code && edit.length < 1000000

        sourceComponent: Syntax.SyntaxHighlighter {
            textEdit: edit
            repository: Syntax.Repository
            definition: sheet.kind
            theme: Theme.dark ? "Breeze Dark" : "Breeze Light"
        }
    }

    Flickable {
        id: flick

        anchors.fill: parent
        contentWidth: sheet.wrap ? width : Math.max(width, edit.x + edit.implicitWidth + 20)
        contentHeight: edit.height + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        // Only the numbers that can be seen.
        Repeater {
            id: numbers

            readonly property int begin: sheet.lineAt(edit.positionAt(0, Math.max(0, flick.contentY)))

            model: Math.min(sheet.starts.length - begin, Math.ceil(flick.height / Math.max(10, sheet.size)) + 2)

            Words {
                required property int index
                readonly property int line: numbers.begin + index

                x: 8
                // Named, so that they move when the text does.
                y: (edit.contentHeight, edit.width, edit.positionToRectangle(sheet.starts[line] ?? 0).y)
                width: edit.x - 20
                horizontalAlignment: Text.AlignRight
                text: line + 1
                color: Theme.soft
                opacity: 0.7
                font.pixelSize: sheet.size - 2
            }
        }

        TextEdit {
            id: edit

            property bool ready: false

            x: 30 + String(sheet.starts.length).length * sheet.size * 0.62
            width: sheet.wrap ? flick.width - x - 20 : Math.max(implicitWidth, flick.width - x - 20)
            height: Math.max(implicitHeight, flick.height - 20)
            wrapMode: sheet.wrap ? TextEdit.Wrap : TextEdit.NoWrap
            textFormat: TextEdit.PlainText
            readOnly: sheet.page.locked
            selectByMouse: true
            persistentSelection: true
            focus: true
            color: Theme.text
            selectionColor: Theme.accent
            selectedTextColor: Theme.water
            font.family: sheet.code ? "monospace" : Theme.letters
            font.pixelSize: sheet.size
            tabStopDistance: sheet.size * 0.6 * 4
            Accessible.name: qsTr("Text of %1").arg(sheet.page.name)
            onTextChanged: if (ready) {
                sheet.page.now++;
                soon.restart();
                pause.restart();
            }
            onCursorRectangleChanged: {
                const at = cursorRectangle;
                if (at.y < flick.contentY)
                    flick.contentY = at.y;
                else if (at.y + at.height > flick.contentY + flick.height)
                    flick.contentY = at.y + at.height - flick.height;
                if (!sheet.wrap)
                    flick.contentX = Math.max(0, Math.min(flick.contentWidth - flick.width, Math.max(x + at.x - flick.width + 40, Math.min(flick.contentX, at.x))));
            }
            // A new line begins as far in as the one before.
            Keys.onReturnPressed: event => {
                if (readOnly || selectedText) {
                    event.accepted = false;
                    return;
                }
                const at = cursorPosition;
                const line = getText(sheet.starts[sheet.lineAt(at)] ?? 0, at);
                insert(at, "\n" + (/^[ \t]*/.exec(line)?.[0] ?? ""));
            }
        }
    }
}
