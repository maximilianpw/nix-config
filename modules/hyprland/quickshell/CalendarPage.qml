import QtQuick
import Quickshell
import Quickshell.Io

Column {
    id: root
    spacing: 10
    readonly property date today: clock.date
    SystemClock { id: clock; precision: SystemClock.Minutes }
    property date selected: new Date()
    readonly property date first: new Date(selected.getFullYear(), selected.getMonth(), 1)
    readonly property date start: new Date(first.getFullYear(), first.getMonth(), 1 - (first.getDay() + 6) % 7)
    readonly property int cell: Math.floor((width - 12) / 7)
    property var events: []
    property bool failed: false
    property bool pending: false

    function day(offset) {
        return new Date(start.getFullYear(), start.getMonth(), start.getDate() + offset);
    }
    function move(months) {
        selected = new Date(first.getFullYear(), first.getMonth() + months, 1);
    }
    function onDate(date) {
        const next = new Date(date.getFullYear(), date.getMonth(), date.getDate() + 1);
        return events.filter(e => e.start < next && (e.end > date || e.start >= date));
    }
    function localDate(iso, allDay) {
        // All-day dates are floating calendar days, not instants in the user's zone.
        return new Date(allDay ? iso.substring(0, 10) + "T00:00:00" : iso);
    }
    function load() {
        if (query.running) { pending = true; return; }
        pending = false;
        query.command = ["desktop-agenda", day(-1).toISOString(), day(43).toISOString()];
        query.running = true;
    }
    onStartChanged: Qt.callLater(load)
    Timer { interval: 60000; repeat: true; running: true; onTriggered: root.load() }
    Process {
        id: query
        stdout: StdioCollector { id: result }
        onExited: code => {
            if (root.pending) { Qt.callLater(root.load); return; }
            try {
                if (code !== 0) throw new Error("Calendar unavailable");
                root.events = JSON.parse(result.text).map(e => {
                    const start = root.localDate(e.start, e.allDay);
                    let end = root.localDate(e.end, e.allDay);
                    if (e.allDay && end <= start) end = new Date(start.getFullYear(), start.getMonth(), start.getDate() + 1);
                    return {title: e.summary || "Untitled event", uid: e.uid, occurrence: e.start, allDay: e.allDay, start, end};
                }).sort((a, b) => a.start - b.start);
                root.failed = false;
            } catch (_) {
                root.failed = true;
                root.events = [];
            }
        }
    }
    Row {
        spacing: 6
        Caption {
            width: root.width - 170; height: 34
            text: Qt.formatDate(root.first, "MMMM yyyy")
            font.pixelSize: 17
        }
        Tile { compact: true; width: 36; glyphName: "󰅁"; Accessible.name: "Previous month"; onClicked: root.move(-1) }
        Tile { compact: true; width: 80; text: "Today"; onClicked: root.selected = new Date() }
        Tile { compact: true; width: 36; glyphName: "󰅂"; Accessible.name: "Next month"; onClicked: root.move(1) }
    }
    Grid {
        columns: 7; spacing: 2
        Repeater {
            model: ["M", "T", "W", "T", "F", "S", "S"]
            Caption {
                required property string modelData
                width: root.cell; height: 23; mono: true; text: modelData; horizontalAlignment: Text.AlignHCenter
            }
        }
        Repeater {
            model: 42
            Tile {
                required property int index
                readonly property date date: root.day(index)
                width: root.cell; height: 37
                text: date.getDate()
                flat: true
                highlighted: date.toDateString() === root.today.toDateString()
                Accessible.name: Qt.formatDate(date, "dddd d MMMM")
                active: root.selected.toDateString() === date.toDateString()
                opacity: date.getMonth() === root.first.getMonth() ? 1 : 0.48
                onClicked: root.selected = date
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - 7; width: 4; height: 4; radius: 2; color: Desktop.stripe
                    visible: root.onDate(parent.date).length > 0
                }
            }
        }
    }
    Caption { text: Qt.formatDate(root.selected, "dddd d MMMM").toUpperCase(); mono: true }
    Repeater {
        id: agenda
        model: root.onDate(new Date(root.selected.getFullYear(), root.selected.getMonth(), root.selected.getDate()))
        Tile {
            required property var modelData
            width: root.width
            text: modelData.title; glyphName: "󰃭"
            detail: {
                if (modelData.allDay) return "All day";
                const format = modelData.start.toDateString() === modelData.end.toDateString() ? "HH:mm" : "d MMM HH:mm";
                return Qt.formatDateTime(modelData.start, format) + " – " + Qt.formatDateTime(modelData.end, format);
            }
            onClicked: Desktop.launch(["dcal", "ipc", "ui.openEvent", "uid=" + modelData.uid, "start=" + modelData.occurrence])
        }
    }
    Caption {
        visible: !agenda.count
        text: query.running ? "Checking calendar…" : root.failed ? "Calendar unavailable" : "No events"
        color: root.failed ? Desktop.alert : Desktop.muted
    }
    Tile {
        width: root.width; glyphName: "󰃭"; text: "Open Dux Calendar"; detail: "Manage events and Google accounts"
        onClicked: Desktop.launch(["dcal", "show"])
    }
}
