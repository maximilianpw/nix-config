import QtQuick

Column {
    id: root
    spacing: 8
    Row {
        spacing: 8
        Tile {
            width: root.width - 108; glyphName: "󰂛"; text: "Do not disturb"; active: Desktop.dnd
            onClicked: Desktop.dnd = !Desktop.dnd
        }
        Tile { width: 100; text: "Clear all"; onClicked: Notices.clear() }
    }
    Caption {
        visible: !Notices.live.length && !Notices.history.length
        text: "No notifications"; color: Desktop.muted; height: 42
    }
    Repeater {
        model: Notices.live.concat(Notices.history)
        NoticeCard {
            required property var modelData
            width: root.width; note: modelData
        }
    }
}
