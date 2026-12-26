import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

Column {
    id: root
    required property var host
    spacing: 6
    Caption { visible: !entries.count; text: "No tray applications"; color: Desktop.muted }
    Repeater {
        id: entries
        model: SystemTray.items
        Row {
            id: row
            required property var modelData
            spacing: 6
            function menu() {
                const pos = row.mapToItem(root.host.contentItem, row.width - 32, row.height);
                modelData.display(root.host, pos.x, pos.y);
            }
            Image {
                source: row.modelData.icon; sourceSize.width: 22; sourceSize.height: 22
                width: 30; height: 44; fillMode: Image.Pad
            }
            Tile {
                width: root.width - 36 - (more.visible ? 50 : 0)
                text: row.modelData.title || row.modelData.tooltipTitle || row.modelData.id
                onClicked: {
                    if (row.modelData.onlyMenu) row.menu();
                    else { row.modelData.activate(); Desktop.page = ""; }
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton | Qt.MiddleButton
                    onClicked: event => {
                        if (event.button === Qt.MiddleButton) row.modelData.secondaryActivate();
                        else if (row.modelData.hasMenu) row.menu();
                    }
                    onWheel: event => row.modelData.scroll(event.angleDelta.y, false)
                }
            }
            Tile {
                id: more
                visible: row.modelData.hasMenu; width: 44; glyphName: "󰇙"; Accessible.name: "Menu"
                onClicked: row.menu()
            }
        }
    }
}
