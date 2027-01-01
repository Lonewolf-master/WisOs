import QtQuick
import org.wisos.engine

// Settings, People: a finger instead of the password at the lock screen.
Column {
    id: page

    property bool choosing: false
    readonly property var names: ({
            "right-thumb": qsTr("Right thumb"),
            "right-index-finger": qsTr("Right index finger"),
            "right-middle-finger": qsTr("Right middle finger"),
            "right-ring-finger": qsTr("Right ring finger"),
            "right-little-finger": qsTr("Right little finger"),
            "left-thumb": qsTr("Left thumb"),
            "left-index-finger": qsTr("Left index finger"),
            "left-middle-finger": qsTr("Left middle finger"),
            "left-ring-finger": qsTr("Left ring finger"),
            "left-little-finger": qsTr("Left little finger")
        })
    readonly property var words: ({
            "enroll-completed": qsTr("Done. This finger opens the lock screen now."),
            "enroll-stage-passed": qsTr("Good. Lift it and touch the reader again."),
            "enroll-retry-scan": qsTr("That was not clear. Once more, please."),
            "enroll-swipe-too-short": qsTr("That was too short. Once more, a little slower."),
            "enroll-finger-not-centered": qsTr("Put the finger on the middle of the reader."),
            "enroll-remove-and-retry": qsTr("Lift the finger and touch the reader again."),
            "enroll-data-full": qsTr("The reader has no room for another finger."),
            "enroll-duplicate": qsTr("This finger is known already."),
            "enroll-disconnected": qsTr("The reader is gone."),
            busy: qsTr("The reader is busy. Try again in a moment."),
            refused: qsTr("Nothing was changed.")
        })

    spacing: 4
    Component.onCompleted: fingers.refresh()

    Fingers {
        id: fingers
    }

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
    }

    Words {
        topPadding: 16
        text: qsTr("Fingerprint")
        font.pixelSize: 17
        font.bold: true
    }

    Note {
        text: fingers.there ? qsTr("Your finger opens the lock screen. Your password always works there, too. To sign in after a start and to change the system you still need the password.") : qsTr("No fingerprint reader was found on this PC.")
    }

    Repeater {
        model: fingers.all

        Item {
            id: one

            required property string modelData

            width: page.width
            height: 44

            Words {
                anchors.verticalCenter: parent.verticalCenter
                text: page.names[one.modelData] ?? one.modelData
                font.pixelSize: 15
            }

            TextKey {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                enabled: fingers.phase === ""
                text: qsTr("Remove")
                Accessible.name: qsTr("Remove: %1").arg(page.names[one.modelData] ?? one.modelData)
                onUsed: fingers.remove(one.modelData)
            }
        }
    }

    TextKey {
        visible: fingers.there && fingers.phase === "" && !page.choosing
        text: qsTr("Add a finger")
        onUsed: page.choosing = true
    }

    Flow {
        visible: page.choosing && fingers.phase === ""
        width: page.width
        spacing: 4

        Repeater {
            model: Object.keys(page.names).filter(name => !fingers.all.includes(name))

            TextKey {
                required property string modelData

                text: page.names[modelData]
                onUsed: {
                    page.choosing = false;
                    fingers.add(modelData);
                }
            }
        }
    }

    Note {
        visible: text
        text: fingers.phase === "ask" || fingers.phase === "drop" ? qsTr("One moment. Maybe your password is asked for.") : fingers.phase === "touch" && !fingers.said ? qsTr("Touch the reader with this finger.") : page.words[fingers.said] ?? (fingers.said ? qsTr("This did not work. Please try again.") : "")
        color: fingers.phase === "" && fingers.said && fingers.said !== "enroll-completed" ? Theme.sun : Theme.text
        Accessible.role: Accessible.AlertMessage
        Accessible.name: text
    }

    Rectangle {
        visible: fingers.phase === "touch"
        width: Math.min(320, page.width)
        height: 10
        radius: 5
        color: Theme.dip

        Rectangle {
            width: parent.width * Math.min(1, fingers.passed / Math.max(1, fingers.stages))
            height: parent.height
            radius: 5
            color: Theme.accent

            Behavior on width {
                NumberAnimation {
                    duration: Theme.quick
                }
            }
        }
    }

    TextKey {
        visible: fingers.phase === "touch"
        text: qsTr("Stop")
        onUsed: fingers.stop()
    }
}
