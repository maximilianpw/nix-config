// Adapted from DankMaterialShell Modules/Notifications/NotificationSwipeRow.qml
// and NotificationMetrics.qml (LICENSE.DankMaterialShell), using Qt's spring.
import QtQuick

Item {
    id: root
    required property int index
    required property NotificationSwipeGroup group
    signal dismissed

    readonly property real offset: dismissing ? exitOffset : pull
    property real exitOffset: 0
    property bool dismissing: false
    // Change the grip, rather than jumping half a card's travel at detachment.
    property real grip: group?.detached ? 1 : 0.5
    Behavior on grip { SpringAnimation { spring: 5; damping: 0.5; epsilon: 0.005 } }
    property real pull: {
        if (!group?.row) return 0;
        if (group.row === root) return grip * group.translation;
        if (group.detached) return 0;
        const distance = Math.abs(index - group.row.index);
        return (distance === 1 ? 0.12 : distance === 2 ? 0.04 : 0) * group.translation;
    }
    Behavior on pull {
        enabled: !root.group?.row || root.group.row !== root
        SpringAnimation { spring: 4; damping: 0.32; epsilon: 0.3 }
    }

    function release(velocity = 0) {
        if (group?.row !== root) return;
        const projected = group.translation + velocity * 0.2;
        if (Math.abs(projected) > width * 0.35) dismiss(Math.sign(projected));
        group.end(root);
    }
    function dismiss(direction = 1) {
        if (dismissing) return;
        exitOffset = pull;
        dismissing = true;
        dismissAnimation.to = direction * width;
        dismissAnimation.start();
    }
    Component.onDestruction: group?.end(root)
    NumberAnimation {
        id: dismissAnimation
        target: root; property: "exitOffset"
        duration: 145; easing.type: Easing.OutCubic
        onFinished: root.dismissed()
    }

    DragHandler {
        target: null
        yAxis.enabled: false
        enabled: root.group !== null && !root.dismissing
        grabPermissions: PointerHandler.CanTakeOverFromItems | PointerHandler.CanTakeOverFromHandlersOfDifferentType
        onActiveChanged: {
            if (active) {
                root.group.begin(root);
                return;
            }
            root.release();
        }
        onActiveTranslationChanged: root.group?.drag(root, activeTranslation.x)
    }

    NotificationSwipeWheel {
        enabled: root.group !== null && !root.dismissing
        onBegan: root.group.begin(root)
        onMoved: travel => root.group?.drag(root, travel)
        onEnded: velocity => root.release(velocity)
    }
}
