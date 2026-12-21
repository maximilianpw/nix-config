import QtQuick
import QtQuick.Controls

AbstractButton {
    id: tile
    property string glyphName: ""
    property string detail: ""
    property bool active: false
    property bool danger: false
    property bool compact: false
    property bool flat: false
    property bool highlighted: false
    padding: 0
    property color tint: danger ? Desktop.alert : active ? Desktop.accent : Desktop.text
    implicitWidth: Math.max(36, content.implicitWidth + 24)
    implicitHeight: compact ? 34 : detail ? 58 : 44
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    opacity: enabled ? 1 : 0.48
    scale: down ? 0.97 : 1
    Behavior on scale { enabled: Desktop.motion; NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
    Accessible.name: text || detail
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()
    background: Rectangle {
        radius: tile.compact ? 9 : 12
        color: tile.active ? Qt.alpha(tile.tint, tile.hovered ? 0.25 : 0.16) : tile.hovered ? "#343e4c" : tile.flat ? "transparent" : Desktop.card
        border.width: tile.visualFocus ? 2 : tile.highlighted ? 1 : 0
        border.color: Desktop.accent
        Behavior on color { enabled: Desktop.motion; ColorAnimation { duration: 100 } }
    }
    contentItem: Item {
        id: content
        implicitWidth: (symbol.visible ? symbol.implicitWidth + (tile.text ? 10 : 0) : 0) + Math.max(title.implicitWidth, sub.implicitWidth)
        Caption {
            id: symbol
            glyph: true
            visible: tile.glyphName !== ""
            x: tile.text ? 14 : (parent.width - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            text: tile.glyphName
            color: tile.tint
        }
        Column {
            x: symbol.visible ? symbol.x + symbol.width + 11 : tile.flat ? 1 : 12
            width: Math.max(0, parent.width - x - (tile.flat ? 1 : 12))
            spacing: 2
            anchors.verticalCenter: parent.verticalCenter
            Caption {
                id: title
                width: parent.width
                text: tile.text
                color: tile.tint
                font.weight: Font.DemiBold
                horizontalAlignment: symbol.visible || sub.visible ? Text.AlignLeft : Text.AlignHCenter
            }
            Caption {
                id: sub
                width: parent.width
                visible: text !== ""
                text: tile.detail
                color: Desktop.muted
                font.pixelSize: 12
            }
        }
    }
}
