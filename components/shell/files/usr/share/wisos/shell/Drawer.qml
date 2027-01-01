import QtQuick

// A panel that is only made when somebody opens it, and goes again soon after it
// was closed. Most panels are used a few times a day; their memory is free until then.
Loader {
    id: drawer

    property bool shown: false

    visible: shown
    active: false
    onShownChanged: {
        if (shown)
            active = true;
    }

    Timer {
        interval: 10000
        running: drawer.active && !drawer.shown
        onTriggered: {
            drawer.active = false;
            gc();
        }
    }
}
