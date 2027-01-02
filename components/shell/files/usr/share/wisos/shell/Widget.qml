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
    readonly property bool times: live && visible && about?.needs === "t"
    readonly property string news: live && visible ? about?.news ?? "" : ""
    property string asked: ""
    readonly property string art: live && about?.cover ? Values.player?.trackArtUrl ?? "" : ""
    readonly property string drawing: Drawings.svg(name, look, colour, clock.date, Values.all, {
        surface: String(Theme.water),
        ink: String(Theme.text),
        soft: String(Theme.soft),
        accent: String(Theme.accent),
        font: Theme.letters
    })

    width: about?.size[0] ?? 160
    height: about?.size[1] ?? 160
    Accessible.role: Accessible.Graphic
    Accessible.name: name

    onMeasuresChanged: Values.wanted += measures ? 1 : -1
    onTimesChanged: Values.timing += times ? 1 : -1
    onNewsChanged: read(news)
    Component.onDestruction: {
        read("");
        if (measures)
            Values.wanted -= 1;
        if (times)
            Values.timing -= 1;
    }

    function read(category: string): void {
        if (asked === category)
            return;
        if (asked)
            News.want(asked, -1);
        asked = category;
        if (asked)
            News.want(asked, 1);
    }

    function use(key: var, part: real): void {
        if (key[0] !== "news")
            Values.press(key[0], part);
        else if (key[7] < 0)
            News.turn(key[6], -key[7]);
        else
            News.open(key[6], key[7]);
    }

    // A click on one of its keys. False: there is none here.
    function press(x: real, y: real): bool {
        const key = (about?.keys ?? []).find(one => x >= one[1] && x < one[1] + one[3] && y >= one[2] && y < one[2] + one[4]);
        if (key)
            use(key, (x - key[1]) / key[3]);
        return key !== undefined;
    }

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

    // Only pictures that are on this PC: a song must not make the desktop ask the internet.
    Image {
        visible: status === Image.Ready
        x: widget.about?.cover?.[0] ?? 0
        y: widget.about?.cover?.[1] ?? 0
        width: widget.about?.cover?.[2] ?? 0
        height: width
        source: widget.art.startsWith("file://") ? widget.art : ""
        sourceSize: Qt.size(width * 2, height * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    // For the screen reader; the mouse is handled where the widget can also be dragged.
    Repeater {
        model: widget.live ? widget.about?.keys ?? [] : []

        Item {
            required property var modelData

            x: modelData[1]
            y: modelData[2]
            width: modelData[3]
            height: modelData[4]
            Accessible.role: Accessible.Button
            Accessible.name: modelData[5]
            Accessible.onPressAction: widget.use(modelData, 0.5)
        }
    }
}
