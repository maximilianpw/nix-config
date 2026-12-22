import QtQuick
import Quickshell

Column {
    id: page
    spacing: 8
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property var groups: {
        const result = new Map();
        const notes = Notices.live.concat(Notices.history).sort((a, b) => Notices.timestamp(b) - Notices.timestamp(a));
        for (const note of notes) {
            // DankMaterialShell Services/NotificationService.qml (LICENSE.DankMaterialShell).
            const app = (note.desktopEntry || note.appName || "Notification").toLowerCase();
            if (!result.has(app)) result.set(app, []);
            result.get(app).push(note);
        }
        return result;
    }
    function age(stamp) {
        const minutes = Math.floor((clock.date.getTime() - stamp) / 60000);
        if (minutes < 1) return "Just now";
        if (minutes < 60) return minutes + "m ago";
        if (minutes < 1440) return Math.floor(minutes / 60) + "h ago";
        return Math.floor(minutes / 1440) + "d ago";
    }
    Row {
        spacing: 8
        Tile {
            width: page.width - 108; glyphName: "󰂛"; text: "Do not disturb"; active: Desktop.dnd
            detail: TimeTools.quietUntil > 0 ? "Until " + Qt.formatTime(new Date(TimeTools.quietUntil), "HH:mm")
                : TimeTools.quietUntil < 0 ? "Until switched off" : active ? "During timer" : "Off"
            onClicked: TimeTools.toggleDnd()
        }
        Tile { width: 100; height: 58; text: "Clear all"; onClicked: Notices.clear() }
    }
    Row {
        spacing: 6
        Repeater {
            model: [30, 60, 0]
            Tile {
                required property int modelData
                width: (page.width - 12) / 3; compact: true
                text: modelData ? modelData + " min" : "Until off"
                Accessible.name: "Mute notifications: " + text
                onClicked: TimeTools.silence(modelData)
            }
        }
    }
    Caption { visible: !page.groups.size; text: "No notifications"; color: Desktop.muted; height: 42 }
    move: Transition { NumberAnimation { property: "y"; duration: 175; easing.type: Easing.OutCubic } }
    Repeater {
        model: ScriptModel { values: Array.from(page.groups.keys()) }
        Column {
            id: group
            required property string modelData
            width: page.width; spacing: 6
            readonly property var notes: page.groups.get(modelData) ?? []
            property bool collapsed: false
            NotificationSwipeGroup { id: groupSwipes }
            Tile {
                width: parent.width; compact: true
                glyphName: group.collapsed ? "󰅂" : "󰅀"
                text: (group.notes[0]?.appName || group.modelData) + "   ·   " + group.notes.length
                onClicked: group.collapsed = !group.collapsed
            }
            move: Transition { NumberAnimation { property: "y"; duration: 175; easing.type: Easing.OutCubic } }
            Repeater {
                model: ScriptModel { values: group.collapsed ? [] : group.notes; comparisonMode: ObjectComparison.Identity }
                NoticeCard {
                    required property var modelData
                    width: group.width; note: modelData; swipeGroup: groupSwipes
                    age: page.age(Notices.timestamp(modelData))
                }
            }
        }
    }
}
