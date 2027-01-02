import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

// A tab that grows out of the right edge and shows how the PC is. Windows go over it,
// so it never covers a scroll bar. Point at a ring to read more; a click opens it.
PanelWindow {
    id: side

    readonly property int wide: 62
    readonly property int shoulder: 24
    readonly property var gauges: Gauges.shown
    property int at: -1
    readonly property var told: gauges[at] ?? null

    visible: gauges.length > 0
    anchors.right: true
    implicitWidth: 290
    implicitHeight: body.height
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "wisos-side"
    WlrLayershell.layer: WlrLayer.Bottom
    mask: Region {
        item: body
    }

    // Nothing is measured while the tab is not there.
    onVisibleChanged: count()
    Component.onCompleted: {
        count();
        Light.refresh();
    }
    Component.onDestruction: if (counted)
        Values.wanted -= 1

    property bool counted: false

    function count(): void {
        if (visible === counted)
            return;
        counted = visible;
        Values.wanted += visible ? 1 : -1;
    }

    Item {
        id: body

        anchors.right: parent.right
        width: side.wide
        height: rings.height + 2 * side.shoulder + 20

        // The edge of the screen swells out, and both ends run back into it.
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Theme.horizon ? "#05070c" : Theme.glass
                strokeColor: Theme.horizon ? "transparent" : Theme.edge
                strokeWidth: 1

                PathSvg {
                    path: {
                        const w = side.wide, h = body.height, s = side.shoulder;
                        return `M${w + 2} 0Q${w} ${s} ${w - s} ${s}H${s}Q2 ${s} 2 ${2 * s}V${h - 2 * s}Q2 ${h - s} ${s} ${h - s}H${w - s}Q${w} ${h - s} ${w + 2} ${h}Z`;
                    }
                }
            }
        }

        Column {
            id: rings

            anchors.centerIn: parent
            spacing: 12

            Repeater {
                model: side.gauges.length

                Item {
                    id: ring

                    required property int index
                    readonly property var gauge: side.gauges[index] ?? null
                    readonly property color ink: Theme.horizon ? "white" : Theme.text

                    width: 46
                    height: 58
                    Accessible.role: Accessible.Button
                    Accessible.name: `${gauge?.name}: ${gauge?.text}`
                    Accessible.description: gauge?.detail ?? ""
                    Accessible.onPressAction: Gauges.open(gauge.id)

                    Shape {
                        width: 40
                        height: 40
                        x: 3
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: Qt.alpha(ring.ink, 0.18)
                            strokeWidth: 4

                            PathAngleArc {
                                centerX: 20
                                centerY: 20
                                radiusX: 17
                                radiusY: 17
                                startAngle: 0
                                sweepAngle: 360
                            }
                        }

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: ring.gauge?.low ? "#ff8a5c" : Theme.horizon ? "#7fc0ff" : Theme.accent
                            strokeWidth: 4
                            capStyle: ShapePath.RoundCap

                            PathAngleArc {
                                centerX: 20
                                centerY: 20
                                radiusX: 17
                                radiusY: 17
                                startAngle: -90
                                sweepAngle: 360 * Math.max(0.01, Math.min(1, ring.gauge?.part ?? 0))
                            }
                        }
                    }

                    Sign {
                        x: 14
                        y: 11
                        width: 18
                        height: 18
                        source: ring.gauge ? Qt.resolvedUrl(`signs/side-${ring.gauge.id}.svg`) : ""
                        color: ring.ink
                    }

                    Words {
                        y: 42
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: ring.gauge?.text ?? ""
                        color: ring.ink
                        font.pixelSize: 12
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onEntered: side.at = ring.index
                        onExited: if (side.at === ring.index)
                            side.at = -1
                        // The right button chooses what stands here.
                        onClicked: mouse => mouse.button === Qt.RightButton ? Actions.panel("side") : Gauges.open(ring.gauge.id)
                    }
                }
            }
        }
    }

    Rectangle {
        id: card

        visible: side.told !== null
        anchors.right: body.left
        anchors.rightMargin: 10
        y: Math.max(0, Math.min(side.height - height, rings.y + side.at * 70 + 20 - height / 2))
        width: 210
        height: words.height + 24
        radius: 16
        color: Theme.water
        border.color: Theme.edge

        Column {
            id: words

            x: 14
            y: 12
            width: parent.width - 28
            spacing: 2

            Words {
                width: parent.width
                text: side.told ? `${side.told.name}  ${side.told.text}` : ""
                font.pixelSize: 15
                font.bold: true
            }

            Words {
                width: parent.width
                wrapMode: Text.Wrap
                text: side.told?.detail ?? ""
                color: Theme.soft
                font.pixelSize: 13
            }
        }
    }
}
