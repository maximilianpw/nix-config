import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: meter
    screen: Desktop.focusedScreen
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "desktop-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    color: "transparent"; mask: Region {}
    implicitWidth: 76; implicitHeight: 338
    visible: Desktop.osdVisible || progress > 0
    property real progress: Desktop.osdVisible ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Desktop.osdVisible ? 245 : 170 } }
    readonly property bool light: Desktop.osd === "brightness"
    readonly property bool microphone: Desktop.osd === "microphone"
    readonly property var audio: microphone ? Desktop.mic : Desktop.audio
    readonly property bool muted: !light && !!audio?.muted
    readonly property int percent: light ? Math.max(0, Desktop.brightness) : Math.round((audio?.volume ?? 0) * 100)
    property real length: muted ? 60 : 220
    Behavior on length { NumberAnimation { duration: 185; easing.type: Easing.OutCubic } }

    // Rotate only the surface. The label and glyph stay upright.
    LiquidPanel {
        id: edge
        visible: !Desktop.fullscreen
        x: parent.width; y: (parent.height - width) / 2
        width: meter.length; height: 56; rotation: 90; transformOrigin: Item.TopLeft
        progress: meter.progress; dockedRight: false
    }
    Squircle {
        width: 48; height: meter.length - 8; radius: 22
        x: parent.width - (Desktop.fullscreen ? 12 + width * meter.progress : edge.depth - 4)
        anchors.verticalCenter: parent.verticalCenter
        opacity: Desktop.fullscreen ? meter.progress : edge.contentOpacity
        color: Desktop.fullscreen ? Desktop.base : Desktop.card
        Caption {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 1 + (1 - track.opacity) * 6; height: 38; glyph: true
            text: meter.light ? "󰃠" : meter.microphone ? (meter.muted ? "󰍭" : "󰍬") : (meter.muted ? "󰝟" : "󰕾")
        }
        Rectangle {
            id: track
            anchors.horizontalCenter: parent.horizontalCenter
            y: 40; width: 10; height: Math.max(0, parent.height - 76); radius: 5
            color: Desktop.track; opacity: edge.ramp(0, 0.6) * Math.min(1, height / 55)
            Rectangle {
                anchors.bottom: parent.bottom; width: parent.width; radius: 5; color: Desktop.accent
                property real fill: Math.min(1, meter.percent / 100)
                Behavior on fill { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                height: parent.height * fill
            }
        }
        Caption {
            anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
            height: 36; mono: true; color: Desktop.text; opacity: track.opacity
            text: meter.percent + "%"
        }
    }
}
