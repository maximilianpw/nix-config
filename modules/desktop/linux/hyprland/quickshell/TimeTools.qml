pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: time
    // Zero = off, -1 = manual; a positive deadline is independent of focus sessions.
    property real quietUntil: 0
    property bool quietFocus: false
    readonly property bool dnd: quietUntil !== 0 || (quietFocus && running && !stopwatch)
    function silence(minutes) {
        quietUntil = minutes > 0 ? Date.now() + minutes * 60000 : -1;
    }
    function toggleDnd() {
        if (!dnd) { silence(0); return; }
        if (running && !stopwatch) quietFocus = false;
        quietUntil = 0;
    }
    Timer {
        running: time.quietUntil > 0; repeat: true; interval: 1000
        onTriggered: if (Date.now() >= time.quietUntil) time.quietUntil = 0
    }

    // Stopwatch laps and formatting: DankMaterialShell PLUGINS/DashTabExample/
    // StopwatchTab.qml (LICENSE.DankMaterialShell). Keep all timing state local.
    property bool stopwatch: false
    property var laps: []
    function lap() {
        if (!stopwatch || !running) return;
        update();
        laps = [elapsed].concat(laps).slice(0, 99);
    }

    function pad2(value) {
        return String(value).padStart(2, "0");
    }

    function format(ms, showHundredths = true) {
        const centis = Math.floor(ms / 10);
        const seconds = Math.floor(centis / 100);
        const minutes = Math.floor(seconds / 60);
        const hours = Math.floor(minutes / 60);
        const clock = (hours > 0 ? hours + ":" : "") + pad2(minutes % 60) + ":" + pad2(seconds % 60);
        return showHundredths ? clock + "." + pad2(centis % 100) : clock;
    }

    property int minutes: 25
    property real startedAt: 0
    property real elapsed: 0
    readonly property bool running: startedAt > 0
    readonly property bool finished: !stopwatch && elapsed >= minutes * 60000
    readonly property bool active: running || elapsed > 0
    readonly property real fraction: stopwatch ? (elapsed % 60000) / 60000 : elapsed / (minutes * 60000)
    readonly property int remaining: Math.max(0, Math.ceil((minutes * 60000 - elapsed) / 1000))
    readonly property string display: stopwatch ? format(elapsed, false) : Math.floor(remaining / 60) + ":" + pad2(remaining % 60)

    function reset() {
        startedAt = 0;
        elapsed = 0;
        laps = [];
    }
    function toggle() {
        if (running) {
            update();
            startedAt = 0;
        } else {
            if (finished) reset();
            startedAt = Date.now() - elapsed;
        }
    }
    function update() {
        // Use the clock, not a tick counter, so suspend and delayed frames don't add time.
        elapsed = Math.max(0, Date.now() - startedAt);
        if (finished) {
            elapsed = minutes * 60000;
            startedAt = 0;
            Quickshell.execDetached(["notify-send", "-a", "Clock", "Timer finished", minutes + (minutes === 1 ? " minute" : " minutes")]);
        }
    }
    Timer {
        running: time.running; repeat: true
        interval: time.stopwatch && Desktop.page === "timer" ? 40 : 250
        onTriggered: time.update()
    }
}
