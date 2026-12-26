// DankMaterialShell Modules/Notifications/NotificationSwipeWheel.qml (LICENSE.DankMaterialShell).
import QtQuick
import "WheelInput.js" as WheelInput

WheelHandler {
    id: handler

    property real travel: 0
    property real drift: 0
    property bool engaged: false
    property var samples: []
    readonly property Timer settle: Timer {
        interval: 500
        onTriggered: handler.finish()
    }

    signal began
    signal moved(real travel)
    signal ended(real velocity)

    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    orientation: Qt.Horizontal
    blocking: false
    target: null

    function finish() {
        settle.stop();
        const fling = WheelInput.flingVelocity(samples, Date.now(), 100, 2500);
        travel = 0;
        drift = 0;
        samples = [];
        if (!engaged)
            return;
        engaged = false;
        ended(fling);
    }

    onWheel: event => {
        if (!WheelInput.isTouchpad(event))
            return;
        const now = Date.now();
        // Qt Wayland negates finger deltas; natural scrolling flips them back and reports inverted
        const delta = (event.inverted ? event.pixelDelta.x : -event.pixelDelta.x) * 3.5;
        travel += delta;
        drift += event.pixelDelta.y * 3.5;
        samples = samples.filter(s => now - s.time < 100).concat({
            "delta": delta,
            "time": now
        });
        settle.restart();
        if (!engaged) {
            if (Math.abs(travel) < 12 || Math.abs(travel) <= Math.abs(drift))
                return;
            engaged = true;
            began();
        }
        moved(travel);
    }

    onActiveChanged: {
        if (!active)
            finish();
    }
}
