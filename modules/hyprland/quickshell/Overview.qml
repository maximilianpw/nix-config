import QtQuick
import Quickshell.Wayland
import Quickshell.Hyprland

Grid {
    id: root
    required property real availableHeight
    columns: 3; spacing: 10
    readonly property real cellHeight: Math.max(130, Math.min(230, (availableHeight - 20) / 3))

    function focusWorkspace(number: int) {
        Desktop.page = "";
        Hyprland.dispatch("hl.dsp.focus({ workspace = " + number + " })");
    }

    Repeater {
        model: 9
        DropArea {
            id: space
            required property int index
            readonly property int number: index + 1
            readonly property var ws: Hyprland.workspaces.values.find(w => w.id === number)
            width: (root.width - 20) / 3; height: root.cellHeight
            z: dragging ? 1 : 0
            property bool dragging: false
            onDropped: drop => {
                const address = drop.source.windowAddress;
                if (!/^[0-9a-f]+$/.test(address)) return;
                Hyprland.dispatch('hl.dsp.window.move({ window = "address:0x' + address + '", workspace = ' + number + ', follow = false })');
                drop.acceptProposedAction();
            }
            Tile {
                anchors.fill: parent
                active: !!space.ws?.active || space.containsDrag
                Accessible.name: "Workspace " + space.number
                onClicked: root.focusWorkspace(space.number)
            }
            Caption {
                x: 12; height: 32; width: parent.width - 24
                mono: true; color: space.ws?.active ? Desktop.accent : Desktop.muted
                text: "0" + space.number + (space.ws?.monitor ? "   ·   " + space.ws.monitor.name : "")
            }
            Grid {
                id: previews
                x: 8; y: 32; width: parent.width - 16; height: parent.height - 40
                columns: Math.ceil(Math.sqrt(Math.max(1, windows.count))); spacing: 4
                Repeater {
                    id: windows
                    model: space.ws?.toplevels ?? null
                    Item {
                        id: slot
                        required property var modelData
                        width: (previews.width + 4) / previews.columns - 4
                        height: (previews.height + 4) / Math.max(1, Math.ceil(windows.count / previews.columns)) - 4
                        z: pointer.drag.active ? 1 : 0
                        Rectangle {
                            id: preview
                            readonly property string windowAddress: slot.modelData.address
                            width: slot.width; height: slot.height; radius: 8
                            color: Desktop.base
                            border.color: pointer.containsMouse ? Desktop.accent : "transparent"
                            Drag.active: pointer.drag.active
                            Drag.hotSpot.x: width / 2; Drag.hotSpot.y: height / 2
                            ScreencopyView {
                                id: image
                                captureSource: slot.modelData.wayland
                                constraintSize: Qt.size(Math.max(1, preview.width - 8), Math.max(1, preview.height - 28))
                                x: (parent.width - width) / 2; y: (parent.height - 20 - height) / 2
                                visible: hasContent && parent.height > 32
                            }
                            Caption {
                                x: 6; width: parent.width - 12; height: 20
                                y: image.visible ? parent.height - height - 2 : (parent.height - height) / 2
                                horizontalAlignment: Text.AlignHCenter; font.pixelSize: 12
                                text: slot.modelData.title || slot.modelData.wayland?.appId || "Window"
                            }
                            MouseArea {
                                id: pointer
                                anchors.fill: parent; hoverEnabled: true; preventStealing: true
                                drag.target: preview; drag.smoothed: false
                                drag.onActiveChanged: space.dragging = drag.active
                                onReleased: {
                                    if (drag.active) preview.Drag.drop();
                                    preview.x = preview.y = 0;
                                }
                                onCanceled: preview.x = preview.y = 0
                                onClicked: {
                                    const address = preview.windowAddress;
                                    Desktop.page = "";
                                    Hyprland.dispatch('hl.dsp.focus({ window = "address:0x' + address + '" })');
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
