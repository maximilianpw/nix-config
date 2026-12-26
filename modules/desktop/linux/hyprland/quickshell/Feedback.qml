import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
    required property int panelInset

    PanelWindow {
        id: toast
        screen: Desktop.focusedScreen
        readonly property bool open: Notices.popups.length > 0
        property real progress: open ? 1 : 0
        Behavior on progress { NumberAnimation { duration: toast.open ? 270 : 185 } }
        visible: !Desktop.dnd && cards.count > 0
        anchors { right: true; top: true }
        margins.right: Math.min(panelInset, Math.max(0, (screen?.width ?? 0) - implicitWidth))
        exclusionMode: Desktop.fullscreen ? ExclusionMode.Ignore : ExclusionMode.Normal
        WlrLayershell.namespace: "desktop-toast"
        WlrLayershell.layer: WlrLayer.Overlay
        color: "transparent"
        // Leave room for the concave joins, but only the cards take clicks.
        implicitWidth: Math.min(370, screen?.width ?? 370)
        implicitHeight: Math.ceil(drop.height) + 56
        mask: Region {
            x: stack.x; y: stack.y; width: stack.width
            height: toast.open && stack.opacity > 0.5 ? stack.height : 0
        }
        LiquidPanel {
            id: drop
            visible: !Desktop.fullscreen
            x: 56; width: parent.width - x
            height: stack.implicitHeight + 10
            progress: toast.progress; dockedRight: true
            Behavior on height {
                enabled: toast.progress === 1 && toast.open
                NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
            }
        }
        Column {
            id: stack
            NotificationSwipeGroup { id: popupSwipes }
            // Without a bar to join, float the same cards 12px inside the screen.
            width: drop.width - 16; spacing: 5
            x: parent.width - width - (Desktop.fullscreen ? 12 : 8)
            y: Desktop.fullscreen ? 12 * opacity : drop.depth - drop.height + 2
            opacity: Desktop.fullscreen ? drop.ramp(0, 0.75) : drop.contentOpacity
            move: Transition { NumberAnimation { property: "y"; duration: 180; easing.type: Easing.OutCubic } }
            add: Transition { NumberAnimation { property: "y"; from: -14; duration: 180; easing.type: Easing.OutCubic } }
            Repeater {
                id: cards
                // Keep the last cards through a normal exit, but drop them immediately when muted.
                model: ScriptModel {
                    comparisonMode: ObjectComparison.Identity
                    Binding on values {
                        when: toast.open || toast.progress === 0 || Desktop.dnd
                        value: Notices.popups
                        restoreMode: Binding.RestoreNone
                    }
                }
                NoticeCard {
                    required property var modelData
                    note: modelData; width: stack.width; popup: true; swipeGroup: popupSwipes
                    // A second arrival can interrupt the positioner's add transition.
                    NumberAnimation on reveal { from: 0; to: 1; duration: 145 }
                    RetainableLock { object: modelData; locked: true }
                }
            }
        }
    }
    EdgeMeter {}
}
