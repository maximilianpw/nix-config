import QtQuick
import QtQuick.Controls

Row {
    id: level
    required property string icon
    required property string label
    required property real percent
    property int minimum: 0
    property bool muted: false
    signal adjusted(int percent)
    signal toggle
    spacing: 12
    Tile {
        width: 38; compact: true; glyphName: level.icon
        Accessible.name: level.label
        danger: level.muted
        onClicked: level.toggle()
    }
    Slider {
        id: slider
        width: level.width - 38 - 42 - 2 * level.spacing
        height: 34
        Accessible.name: level.label
        from: level.minimum; to: 100; stepSize: 1
        Binding on value { value: level.percent; when: !slider.pressed; restoreMode: Binding.RestoreNone }
        wheelEnabled: true
        onMoved: level.adjusted(Math.round(value))
        background: Rectangle {
            x: slider.leftPadding; y: (slider.height - height) / 2
            width: slider.availableWidth; height: 8; radius: 4
            color: Desktop.track
            Rectangle {
                width: parent.width * slider.visualPosition; height: parent.height; radius: 4
                color: level.muted ? Desktop.muted : Desktop.accent
            }
        }
        handle: Rectangle {
            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
            y: (slider.height - height) / 2
            width: 6; height: slider.pressed || slider.visualFocus ? 24 : 18; radius: 3
            color: slider.visualFocus ? Desktop.text : Desktop.accent
        }
    }
    Caption {
        width: 42; height: 34; mono: true
        horizontalAlignment: Text.AlignRight
        text: Math.round(slider.value) + "%"
    }
}
