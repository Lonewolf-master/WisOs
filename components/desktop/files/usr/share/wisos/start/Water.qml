import QtQuick

// The picture of the start screen (Plymouth), for the sign-in and the loading
// screen: the same parts at the same places, so nothing jumps in between.
Rectangle {
    id: water

    property bool moving: true
    property bool asking: false
    // The line can sink to where Waterline has it.
    property real line: Math.floor(height / 2 + 30)
    property real shown: 1

    gradient: Gradient {
        GradientStop {
            position: 0
            color: "#061c22"
        }
        GradientStop {
            position: 1
            color: "#0b3038"
        }
    }

    Image {
        y: water.line
        width: parent.width
        height: parent.height - y
        source: "water.png"
        smooth: false
    }

    Image {
        id: swell

        x: Math.floor((parent.width - width) / 2)
        y: water.line - 22
        source: "swell.png"
    }

    Item {
        id: beat

        property real lift: 0

        anchors.fill: parent
        opacity: water.shown

        SequentialAnimation on lift {
            running: water.moving && !water.asking
            loops: Animation.Infinite

            NumberAnimation {
                to: 4
                duration: 1900
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                to: -4
                duration: 1900
                easing.type: Easing.InOutSine
            }
        }

        Image {
            x: Math.floor((parent.width - width) / 2)
            y: water.line - 140 - beat.lift
            source: "mark.png"
        }

        Image {
            visible: !water.asking
            x: Math.floor((parent.width - width) / 2)
            y: water.line + 10 + beat.lift
            source: "mirror.png"
        }

        Image {
            visible: !water.asking
            x: Math.floor((parent.width - width) / 2)
            y: water.line + 134
            source: "word.png"
        }

        Repeater {
            model: [-1, 1]

            Image {
                id: glint

                required property int modelData
                property real way: 0

                x: (parent.width - width) / 2 + modelData * (230 + way * (parent.width / 2 - 100))
                y: water.line - 2
                opacity: Math.sin(way * Math.PI)
                source: "glint.png"

                NumberAnimation on way {
                    running: water.moving && !water.asking
                    loops: Animation.Infinite
                    from: 0
                    to: 1
                    duration: 2200
                }
            }
        }
    }
}
