import QtQuick
import QtQuick.Shapes

// In the Island while somebody speaks: a red dot, and a zigzag that follows the voice.
Row {
    id: wave

    property color ink: Theme.text
    property color glow: Theme.accent

    visible: Speech.busy || Speech.phase === "offer"
    spacing: 9
    Accessible.role: Accessible.StaticText
    Accessible.name: says.text || qsTr("Recording")

    Rectangle {
        visible: Speech.phase === "listen"
        anchors.verticalCenter: parent.verticalCenter
        width: 11
        height: 11
        radius: 5.5
        color: "#ff453a"
        // It grows a little with the voice.
        scale: 1 + (Speech.levels[Speech.levels.length - 1] ?? 0) / 250
    }

    Shape {
        id: zigzag

        readonly property int steps: 22

        visible: Speech.phase === "listen"
        anchors.verticalCenter: parent.verticalCenter
        width: (steps - 1) * 4
        height: 22
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: wave.glow
            strokeWidth: 2
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: {
                    const all = Speech.levels, empty = zigzag.steps - all.length, points = [];
                    for (let i = 0; i < zigzag.steps; i++) {
                        const high = i < empty ? 0 : Math.min(1, all[i - empty] / 70);
                        points.push(Qt.point(i * 4, 11 + (i % 2 ? 1 : -1) * (0.5 + high * 9.5)));
                    }
                    return points;
                }
            }
        }
    }

    Words {
        id: says

        visible: text
        anchors.verticalCenter: parent.verticalCenter
        text: ({
                soon: qsTr("Speak in %1").arg(Speech.countdown),
                listen: Alarms.length(Speech.seconds),
                think: qsTr("Writing it down…"),
                offer: qsTr("Your words are ready")
            })[Speech.phase] ?? ""
        color: wave.ink
        font.pixelSize: 15
    }
}
