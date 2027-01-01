import QtQuick
import Quickshell

// Settings, General: the clock of this PC.
Column {
    id: page

    property bool choosing: false

    spacing: 6
    Component.onCompleted: {
        Hours.refresh();
        Alarms.readZones();
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Words {
        width: parent.width
        text: `${clock.date.toLocaleDateString(Qt.locale(), Locale.LongFormat)}, ${clock.date.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)}`
        wrapMode: Text.Wrap
        font.pixelSize: 19
        font.bold: true
    }

    Switch {
        name: qsTr("Set the clock from the internet")
        sign: ""
        there: Hours.canByItself
        on: Hours.byItself
        detail: Hours.exact ? qsTr("The clock is right") : qsTr("Waiting for the internet")
        onUsed: Hours.setByItself(!on)
    }

    Field {
        id: by

        property bool wrong: false

        visible: !Hours.byItself
        width: parent.width
        hint: qsTr("Date and time, like %1").arg(Qt.formatDateTime(clock.date, "yyyy-MM-dd hh:mm"))
        onTextChanged: wrong = false
        onUsed: {
            wrong = !Hours.setTime(text);
            if (!wrong)
                text = "";
        }
    }

    Words {
        visible: text
        width: parent.width
        wrapMode: Text.Wrap
        text: by.wrong ? qsTr("Write it like this: %1").arg(Qt.formatDateTime(clock.date, "yyyy-MM-dd hh:mm")) : Hours.trouble
        color: Theme.sun
        font.pixelSize: 13
    }

    SettingsRow {
        text: qsTr("Time zone: %1").arg(Alarms.cityName(Hours.zone))
        onUsed: {
            page.choosing = !page.choosing;
            city.text = "";
            if (page.choosing)
                city.input.forceActiveFocus();
        }
    }

    Field {
        id: city

        visible: page.choosing
        width: parent.width
        hint: qsTr("A large city near you")
    }

    Repeater {
        model: page.choosing && Alarms.zones.length > 0 ? Alarms.findZones(city.text) : []

        SettingsRow {
            required property string modelData

            text: modelData.replace(/_/g, " ").replace(/\//g, ", ")
            leads: false
            onUsed: {
                page.choosing = false;
                Hours.setZone(modelData);
            }
        }
    }
}
