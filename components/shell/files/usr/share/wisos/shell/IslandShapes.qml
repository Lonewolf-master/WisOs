import QtQuick
import QtQuick.Shapes
import "island.js" as Islands

// The ten shapes of the Island, each drawn small. A click, and the real one changes.
Column {
    id: page

    readonly property var names: ({
            wave: qsTr("Wave"),
            pebble: qsTr("Pebble"),
            notch: qsTr("Notch"),
            pearls: qsTr("Pearls"),
            dial: qsTr("Dial"),
            sunrise: qsTr("Sunrise"),
            leaf: qsTr("Leaf"),
            facet: qsTr("Facet"),
            ribbon: qsTr("Ribbon"),
            thread: qsTr("Thread")
        })

    spacing: 10

    Grid {
        columns: 2
        spacing: 6

        Repeater {
            model: Islands.all

            Rectangle {
                id: one

                required property string modelData
                readonly property bool chosen: Desk.island === modelData
                readonly property bool round: modelData === "dial"
                readonly property int high: Math.round(Islands.highs[modelData] * 0.8)

                width: Math.floor((page.width - 6) / 2)
                height: 84
                radius: 14
                color: area.containsMouse || chosen ? Theme.dip : "transparent"
                border.color: activeFocus ? Theme.sun : chosen ? Theme.accent : Theme.edge
                border.width: chosen || activeFocus ? 2 : 1
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: page.names[modelData]
                Accessible.checked: chosen
                Accessible.onPressAction: Desk.set("island", modelData)
                Keys.onReturnPressed: Desk.set("island", modelData)
                Keys.onSpacePressed: Desk.set("island", modelData)

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        fillColor: Theme.accent
                        strokeColor: "transparent"

                        PathSvg {
                            path: Islands.outline(one.modelData, one.width, one.round ? 92 : 66, one.high, 0, one.high) + (one.modelData === "pearls" ? Islands.pill(one.width / 2 - 33 - 6 - one.high, 10, one.high, one.high, one.high) + Islands.pill(one.width / 2 + 39, 10, one.high, one.high, one.high) : "")
                        }
                    }
                }

                Words {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 59
                    text: page.names[one.modelData]
                    font.pixelSize: 14
                    font.bold: one.chosen
                }

                MouseArea {
                    id: area

                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: Desk.set("island", one.modelData)
                }
            }
        }
    }

    Row {
        visible: Desk.islandOnTop
        spacing: 4

        Repeater {
            model: [[0.88, qsTr("Small")], [1, qsTr("Normal")], [1.18, qsTr("Large")]]

            TextKey {
                required property var modelData

                text: modelData[1]
                chosen: Desk.islandSize === modelData[0]
                onUsed: Desk.set("islandSize", modelData[0])
            }
        }
    }

    Words {
        width: page.width
        wrapMode: Text.Wrap
        text: Theme.horizon ? qsTr("Each desktop keeps its own shape.") : qsTr("The wave rises from the line at the bottom. All others stand at the top. Each desktop keeps its own shape.")
        color: Theme.soft
        font.pixelSize: 13
    }
}
