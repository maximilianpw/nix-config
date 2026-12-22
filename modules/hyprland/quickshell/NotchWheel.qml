import QtQuick
import "WheelInput.js" as WheelInput

WheelHandler {
    id: wheel
    signal stepped(int steps)
    property real distance: 0
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    target: null
    onActiveChanged: if (!active) distance = 0
    onWheel: event => {
        const result = WheelInput.verticalNotchSteps(event, distance);
        distance = result.distance;
        if (result.steps) wheel.stepped(result.steps);
    }
}
