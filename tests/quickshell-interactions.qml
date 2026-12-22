import QtQuick
import Quickshell
import "desktop"
import "desktop/WheelInput.js" as WheelInput

ShellRoot {
    CalendarPage { id: calendar; width: 360 }
    NotificationSwipeGroup { id: group }
    NotificationSwipeRow { id: row; group: group; index: 0; width: 300 }

    function check(ok, message) {
        if (!ok) throw new Error(message);
    }

    // DCommon tests/wheel-input.test.mjs, run against Qt's JS engine
    // (see desktop/LICENSE.DankMaterialShell).
    function checkWheel() {
        const wheel = {phase: Qt.NoScrollPhase, angleDelta: Qt.point(0, -30), pixelDelta: Qt.point(0, -4)};
        let distance = 0;
        for (let i = 0; i < 3; i++) {
            const result = WheelInput.verticalNotchSteps(wheel, distance);
            check(result.steps === 0, "partial notch changed the level");
            distance = result.distance;
        }
        check(WheelInput.verticalNotchSteps(wheel, distance).steps === -1, "lost high-resolution wheel steps");
        check(WheelInput.accumulateSteps(distance, 60, 120).distance === 60, "reversal retained old travel");
        const finger = {phase: Qt.ScrollUpdate, angleDelta: Qt.point(0, -36), pixelDelta: Qt.point(0, -3)};
        const result = WheelInput.verticalNotchSteps(finger, -39);
        check(result.steps === -1 && result.distance === -2, "touchpad lost pixel remainder");
        const samples = [{delta: 20, time: 0}, {delta: 20, time: 20}];
        check(WheelInput.flingVelocity(samples, 25, 100, 2500) === 1600, "wrong fling velocity");
        check(WheelInput.flingVelocity(samples, 120, 100, 2500) === 0, "stale motion triggered a fling");
    }
    function run() {
        checkWheel();
        group.begin(row);
        group.drag(row, 80);
        group.drag(row, 65);
        check(group.detached, "swipe reattached too soon");
        row.release();
        check(!group.row && !row.dismissing, "short drag dismissed a card");
        group.begin(row);
        group.drag(row, 60);
        row.release(600);
        check(row.dismissing, "fast swipe did not dismiss");

        calendar.selectedDate = new Date(2028, 2, 1);
        calendar.shortcut(Qt.Key_Left);
        check(calendar.selectedDate.getMonth() === 1 && calendar.selectedDate.getDate() === 29, "leap day skipped");
        TimeTools.stopwatch = true;
        TimeTools.toggle();
        TimeTools.lap();
        TimeTools.toggle();
        TimeTools.lap();
        check(TimeTools.laps.length === 1, "lap recorded while paused");
        TimeTools.reset();
        check(!TimeTools.laps.length && !TimeTools.active, "reset kept stopwatch state");
        console.log("Interaction checks passed");
    }
    Component.onCompleted: Qt.callLater(() => {
        try { run(); } finally { Qt.quit(); }
    })
}
