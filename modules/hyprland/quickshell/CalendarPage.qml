import QtQuick
import QtQuick.Controls
import Quickshell

Column {
    id: root
    spacing: 10
    SystemClock { id: clock; precision: SystemClock.Minutes }
    property int offset: 0
    readonly property date month: new Date(clock.date.getFullYear(), clock.date.getMonth() + offset, 1)

    Row {
        spacing: 6
        Tile {
            width: root.width - 84; compact: true
            text: Qt.formatDate(root.month, "MMMM yyyy")
            Accessible.name: text + " · Jump to today"
            onClicked: root.offset = 0
        }
        Tile { compact: true; width: 36; glyphName: "󰅁"; Accessible.name: "Previous month"; onClicked: root.offset-- }
        Tile { compact: true; width: 36; glyphName: "󰅂"; Accessible.name: "Next month"; onClicked: root.offset++ }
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
        month: root.month.getMonth()
        year: root.month.getFullYear()
        spacing: 0; padding: 0
        delegate: Item {
            required property var model
            readonly property bool today: model.date.toDateString() === clock.date.toDateString()
            opacity: model.month === days.month ? 1 : 0.38
            Rectangle {
                anchors.centerIn: parent
                width: 32; height: 32; radius: 10
                visible: parent.today; color: Desktop.accent
            }
            Caption {
                anchors.centerIn: parent
                text: parent.model.day
                color: parent.today ? Desktop.base : Desktop.text
                font.weight: parent.today ? Font.Bold : Font.Medium
            }
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            property int delta: 0
            onActiveChanged: if (!active) delta = 0
            onWheel: event => {
                delta += event.angleDelta.y;
                if (Math.abs(delta) >= 120) {
                    root.offset -= Math.sign(delta);
                    delta = 0;
                }
            }
        }
    }
}
