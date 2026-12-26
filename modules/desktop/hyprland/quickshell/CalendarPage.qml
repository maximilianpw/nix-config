import QtQuick
import QtQuick.Controls
import Quickshell

Column {
    id: root
    spacing: 10
    SystemClock { id: clock; precision: SystemClock.Minutes }
    // DankMaterialShell Modules/DDash/Overview/CalendarOverviewCard.qml
    // (LICENSE.DankMaterialShell), without its event service or second date model.
    property date selectedDate: clock.date
    function goToToday() { selectedDate = Qt.binding(() => clock.date); }
    function moveSelection(days) {
        selectedDate = new Date(selectedDate.getFullYear(), selectedDate.getMonth(), selectedDate.getDate() + days);
    }
    function shiftMonth(delta) {
        const next = new Date(selectedDate.getFullYear(), selectedDate.getMonth() + delta, 1);
        const now = clock.date;
        if (next.getFullYear() === now.getFullYear() && next.getMonth() === now.getMonth()) goToToday();
        else selectedDate = next;
    }
    function shortcut(key) {
        switch (key) {
        case Qt.Key_Left: case Qt.Key_H: moveSelection(-1); break;
        case Qt.Key_Right: case Qt.Key_L: moveSelection(1); break;
        case Qt.Key_Up: case Qt.Key_K: moveSelection(-7); break;
        case Qt.Key_Down: case Qt.Key_J: moveSelection(7); break;
        case Qt.Key_PageUp: shiftMonth(-1); break;
        case Qt.Key_PageDown: shiftMonth(1); break;
        case Qt.Key_T: goToToday(); break;
        default: return false;
        }
        return true;
    }

    Row {
        spacing: 6
        Tile {
            width: root.width - 84; compact: true
            text: Qt.formatDate(root.selectedDate, "MMMM yyyy")
            Accessible.name: text + " · Jump to today"
            onClicked: root.goToToday()
        }
        Tile { compact: true; width: 36; glyphName: "󰅁"; Accessible.name: "Previous month"; onClicked: root.shiftMonth(-1) }
        Tile { compact: true; width: 36; glyphName: "󰅂"; Accessible.name: "Next month"; onClicked: root.shiftMonth(1) }
    }
    Row {
        Repeater {
            model: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
            Caption {
                required property string modelData
                width: root.width / 7; height: 23; mono: true; text: modelData
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
    MonthGrid {
        id: days
        width: root.width; height: 222
        locale: Qt.locale("en_GB")
        month: root.selectedDate.getMonth()
        year: root.selectedDate.getFullYear()
        onClicked: date => root.selectedDate = date
        spacing: 0; padding: 0
        delegate: Item {
            required property var model
            readonly property bool today: model.date.toDateString() === clock.date.toDateString()
            readonly property bool selected: model.date.toDateString() === root.selectedDate.toDateString()
            opacity: model.month === days.month ? 1 : 0.38
            Squircle {
                anchors.centerIn: parent
                width: 32; height: 32; radius: 15
                visible: parent.today || parent.selected
                color: parent.today ? Desktop.accent : Desktop.hover
                outline: Desktop.accent
            }
            Caption {
                anchors.centerIn: parent
                text: parent.model.day
                color: parent.today ? Desktop.base : Desktop.text
                font.weight: parent.today ? Font.Bold : Font.Medium
            }
        }
        NotchWheel { onStepped: steps => root.shiftMonth(-steps) }
    }
}
