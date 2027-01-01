//@ pragma UseQApplication
//@ pragma AppId wisos-calculator
// Wis Calculator: sums as they are written, percent, and changing units and money.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    FloatingWindow {
        id: window

        readonly property bool wide: width > 620

        function put(text: string): void {
            field.input.insert(field.input.cursorPosition, text);
            field.input.forceActiveFocus();
        }

        function press(key: string): void {
            if (key === "C")
                field.text = "";
            else if (key === "⌫")
                field.input.cursorPosition > 0 && field.input.remove(field.input.cursorPosition - 1, field.input.cursorPosition);
            else if (key === "=")
                finish();
            else if (key === "√")
                put("√(");
            else
                put(["×", "÷", "−", "+"].includes(key) ? ` ${key} ` : key);
            field.input.forceActiveFocus();
        }

        // The result becomes the start of the next sum.
        function finish(): void {
            if (!Sums.result || Sums.trouble || Sums.asked !== field.text)
                return;
            Sums.keep();
            const plain = Sums.result.replace(/\s/g, "").replace("−", "-");
            if (/^-?[\d.]+(e[-+]?\d+)?$/.test(plain))
                field.text = plain;
        }

        title: qsTr("Calculator")
        implicitWidth: 720
        implicitHeight: 560
        minimumSize: Qt.size(330, 470)
        color: Theme.water
        onVisibleChanged: if (!visible)
            Qt.quit()

        Column {
            id: left

            x: 18
            y: 18
            width: (window.wide ? parent.width - side.width : parent.width) - 36
            spacing: 10

            Field {
                id: field

                width: parent.width
                height: 54
                hint: qsTr("12 × 7, 20% of 80, or 5 km to miles")
                input.font.pixelSize: 22
                input.focus: true
                input.Keys.onEscapePressed: text = ""
                onTextChanged: Sums.ask(text)
                onUsed: window.finish()
            }

            Item {
                width: parent.width
                height: 72

                Words {
                    id: answer

                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: Sums.trouble ? "" : Sums.result
                    font.pixelSize: 42
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 16
                    Accessible.role: Accessible.StaticText
                    Accessible.name: qsTr("Result: %1").arg(text)

                    MouseArea {
                        anchors.fill: parent
                        onClicked: Sums.copy(answer.text)
                    }
                }

                Words {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: ({
                            words: field.text.length > 2 ? qsTr("Not a sum yet.") : "",
                            zero: qsTr("Nothing can be divided by zero."),
                            long: qsTr("This takes too long to work out."),
                            engine: qsTr("The calculator cannot work right now.")
                        })[Sums.trouble] ?? (Sums.money ? qsTr("The rate of exchange may be old.") : "")
                    color: Theme.soft
                    font.pixelSize: 13
                }
            }

            Grid {
                id: keys

                readonly property real side: (width - 4 * spacing) / 5
                readonly property real tall: Math.max(40, Math.min(66, (window.height - 186 - 5 * spacing) / 5))

                width: parent.width
                columns: 5
                spacing: 8

                Repeater {
                    model: ["C", "(", ")", "%", "⌫", "7", "8", "9", "÷", "√", "4", "5", "6", "×", "^", "1", "2", "3", "−", "π", "0", ".", "e", "+", "="]

                    Rectangle {
                        id: key

                        required property string modelData
                        readonly property bool digit: /[\d.]/.test(modelData)

                        width: keys.side
                        height: keys.tall
                        radius: Theme.horizon ? 18 : height / 2
                        color: modelData === "=" ? Theme.accent : at.containsMouse || digit ? Theme.dip : "transparent"
                        border.width: digit || modelData === "=" ? 0 : 1
                        border.color: Theme.dip
                        scale: at.pressed ? 0.95 : 1
                        Accessible.role: Accessible.Button
                        Accessible.name: ({
                                "⌫": qsTr("Delete"),
                                C: qsTr("Clear"),
                                "√": qsTr("Root")
                            })[modelData] ?? modelData
                        Accessible.onPressAction: window.press(modelData)

                        Words {
                            anchors.centerIn: parent
                            text: key.modelData
                            font.pixelSize: 20
                            color: key.modelData === "=" ? Theme.water : Theme.text
                        }

                        MouseArea {
                            id: at

                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: window.press(key.modelData)
                        }
                    }
                }
            }
        }

        Rectangle {
            id: side

            visible: window.wide
            anchors.right: parent.right
            width: 260
            height: parent.height
            color: Theme.dip

            Words {
                x: 18
                y: 24
                text: Sums.past.length ? qsTr("Worked out before") : qsTr("Press Enter to keep a sum here.")
                width: parent.width - 36
                wrapMode: Text.Wrap
                color: Theme.soft
            }

            ListView {
                id: list

                anchors.fill: parent
                anchors.topMargin: 54
                anchors.bottomMargin: 50
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: Sums.past

                delegate: Item {
                    id: one

                    required property var modelData

                    width: list.width
                    height: 54
                    Accessible.role: Accessible.Button
                    Accessible.name: `${modelData.sum} = ${modelData.result}`
                    Accessible.onPressAction: field.text = modelData.sum

                    Words {
                        x: 18
                        y: 6
                        width: parent.width - 36
                        text: one.modelData.sum
                        color: Theme.soft
                        font.pixelSize: 13
                    }

                    Words {
                        x: 18
                        y: 24
                        width: parent.width - 36
                        text: one.modelData.result
                        font.pixelSize: 17
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: field.text = one.modelData.sum
                    }
                }
            }

            TextKey {
                visible: Sums.past.length > 0
                x: 8
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                text: qsTr("Forget them")
                onUsed: Sums.forget()
            }
        }

        IpcHandler {
            target: "program"

            function write(text: string): void {
                field.text = text;
            }

            function state(): string {
                return Sums.trouble || Sums.result;
            }
        }
    }
}
