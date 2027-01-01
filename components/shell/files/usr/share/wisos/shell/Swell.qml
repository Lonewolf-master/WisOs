import QtQuick

// One place where the line rises. Everything that moves does so here, with one spring.
QtObject {
    id: swell

    property real x: 0
    property real w: 100
    property real h: 0
    // How far its foot reaches out on both sides.
    property real foot: 22

    Behavior on x {
        enabled: Theme.moves

        SpringAnimation {
            spring: 5
            damping: 0.42
            epsilon: 0.3
        }
    }
    Behavior on w {
        enabled: Theme.moves

        SpringAnimation {
            spring: 5
            damping: 0.42
            epsilon: 0.3
        }
    }
    Behavior on h {
        enabled: Theme.moves

        SpringAnimation {
            spring: 5
            damping: 0.42
            epsilon: 0.3
        }
    }
}
