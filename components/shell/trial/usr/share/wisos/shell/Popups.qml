import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland

PanelWindow {
    visible: Notices.fresh.length > 0
    anchors.top: true
    anchors.right: true
    margins.top: 8
    margins.right: 10
    implicitWidth: 340
    implicitHeight: Math.max(1, cards.height)
    exclusionMode: ExclusionMode.Normal
    color: "transparent"
    WlrLayershell.namespace: "wisos-notices"
    WlrLayershell.layer: WlrLayer.Overlay

    Column {
        id: cards

        spacing: 8

        Repeater {
            model: ScriptModel {
                values: Notices.fresh
            }

            NoticeCard {
                id: card

                required property var modelData

                notice: modelData

                HoverHandler {
                    id: pointer
                }

                Timer {
                    interval: 6000
                    running: !pointer.hovered && card.notice?.urgency !== NotificationUrgency.Critical
                    onTriggered: Notices.hide(card.notice)
                }
            }
        }
    }
}
