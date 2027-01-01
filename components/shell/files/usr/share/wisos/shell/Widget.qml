import QtQuick
import Quickshell
import "widgets.js" as Drawings

// One widget. It is drawn again only when what it shows has changed.
Item {
    id: widget

    required property string name
    property string look: "Surface"
    property string colour: "Own"
    // In the gallery a still picture is enough.
    property bool live: true
    readonly property var about: Widgets.names.find(one => one.name === name)
    readonly property bool measures: live && visible && about?.needs === "p"
    readonly property string drawing: Drawings.svg(name, look, colour, clock.date, Values.all, {
        surface: String(Theme.water),
        ink: String(Theme.text),
        soft: String(Theme.soft),
        accent: String(Theme.accent),
        font: Theme.letters
    })

    width: about?.wide ? 340 : 160
    height: 160
    Accessible.role: Accessible.Graphic
    Accessible.name: name

    onMeasuresChanged: Values.wanted += measures ? 1 : -1
    Component.onDestruction: if (measures)
        Values.wanted -= 1

    SystemClock {
        id: clock

        enabled: widget.live
        precision: widget.about?.needs === "s" ? SystemClock.Seconds : SystemClock.Minutes
    }

    Image {
        anchors.fill: parent
        source: "data:image/svg+xml;utf8," + encodeURIComponent(widget.drawing)
        sourceSize: Qt.size(width, height)
        // The old drawing stays until the new one is ready, so nothing flickers.
        retainWhileLoading: true
        cache: false
    }
}
