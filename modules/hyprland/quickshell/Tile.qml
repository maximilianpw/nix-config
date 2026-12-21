import QtQuick
import QtQuick.Controls

AbstractButton {
    id: tile
    property string glyphName: ""
    property string detail: ""
    property bool active: false
    property bool danger: false
    property bool compact: false
    padding: 0
    readonly property bool filled: active && !danger
    property color tint: danger ? Desktop.alert : filled ? Desktop.base : Desktop.text
    implicitWidth: Math.max(36, content.implicitWidth + 24)
    implicitHeight: compact ? 34 : detail ? 58 : 44
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    opacity: enabled ? 1 : 0.48
    scale: down ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
    Accessible.name: text || detail
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()
    background: Squircle {
        radius: tile.compact ? 16 : 22
        color: tile.filled ? (tile.hovered ? Desktop.text : Desktop.accent) : (tile.hovered ? Desktop.hover : Desktop.card)
        outline: tile.visualFocus ? Desktop.text : "transparent"
        Behavior on color { ColorAnimation { duration: 100 } }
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
            x: symbol.visible ? symbol.x + symbol.width + 11 : 12
            width: Math.max(0, parent.width - x - 12)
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
                color: tile.filled ? Desktop.track : Desktop.muted
                font.pixelSize: 12
            }
        }
    }
}
