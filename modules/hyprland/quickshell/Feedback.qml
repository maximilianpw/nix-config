import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
    PanelWindow {
        screen: Desktop.focusedScreen
        visible: Notices.popups.length > 0
        anchors { right: true; top: true }
        margins { top: 10; right: 10 }
        exclusionMode: ExclusionMode.Normal
        WlrLayershell.namespace: "desktop-toast"
        WlrLayershell.layer: WlrLayer.Overlay
        color: "transparent"
        implicitWidth: Math.min(365, (screen?.width ?? 400) - 20)
        implicitHeight: stack.height
        Column {
            id: stack
            width: parent.width; spacing: 8
            Repeater {
                model: Notices.popups
                NoticeCard {
                    required property var modelData
                    note: modelData; width: stack.width
                }
            }
        }
    }
    PanelWindow {
        id: osd
        screen: Desktop.focusedScreen
        visible: Desktop.osd !== ""
        anchors.bottom: true
        margins.bottom: 56
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "desktop-osd"
        WlrLayershell.layer: WlrLayer.Overlay
        color: "transparent"; mask: Region {}
        implicitWidth: 288; implicitHeight: 54
        readonly property bool light: Desktop.osd === "brightness"
        readonly property bool microphone: Desktop.osd === "microphone"
        readonly property var audio: microphone ? Desktop.mic : Desktop.audio
        readonly property bool muted: !light && !!audio?.muted
        readonly property int percent: light ? Desktop.brightness : Math.round((audio?.volume ?? 0) * 100)
        Rectangle {
            anchors.fill: parent; radius: 18; color: Desktop.base
            Caption {
                x: 16; height: parent.height; glyph: true
                text: osd.light ? "󰃠" : osd.microphone ? "󰍬" : osd.muted ? "󰝟" : "󰕾"
                color: osd.muted ? Desktop.alert : Desktop.accent
            }
            Rectangle {
                x: 48; y: 24; width: 164; height: 6; radius: 3; color: Desktop.card
                Rectangle {
                    width: parent.width * Math.min(1, Math.max(0, osd.percent / 100))
                    height: 6; radius: 3; color: osd.muted ? Desktop.muted : Desktop.accent
                }
            }
            Caption {
                x: 224; width: 48; height: parent.height; horizontalAlignment: Text.AlignRight
                mono: true; text: osd.muted ? "MUTE" : osd.percent + "%"
            }
        }
    }
}
