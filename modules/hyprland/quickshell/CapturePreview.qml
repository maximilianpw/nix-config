import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: preview
    property string path: ""
    function show(file: string) {
        if (Desktop.popupsMuted) return;
        path = file;
        expire.restart();
    }
    function run(action: string) {
        Quickshell.execDetached(["screenshot", action, path]);
        path = "";
    }
    screen: Desktop.focusedScreen
    visible: path !== ""
    Connections {
        target: Desktop
        function onPopupsMutedChanged() { if (Desktop.popupsMuted) preview.path = ""; }
    }
    anchors { right: true; bottom: true }
    margins { bottom: 18; right: 18 }
    implicitWidth: 330; implicitHeight: 248
    color: "transparent"
    WlrLayershell.namespace: "desktop-capture"
    WlrLayershell.layer: WlrLayer.Overlay
    Timer { id: expire; interval: 6000; onTriggered: preview.path = "" }
    HoverHandler { onHoveredChanged: if (hovered) expire.stop(); else expire.restart() }
    Squircle {
        anchors.fill: parent; radius: 27; color: Desktop.base
        Caption { x: 14; y: 10; text: "Saved and copied"; color: Desktop.accent }
        Image {
            x: 12; y: 38; width: 306; height: 150; fillMode: Image.PreserveAspectFit
            asynchronous: true; cache: false; sourceSize: Qt.size(612, 300)
            source: preview.path ? "file://" + preview.path : ""
        }
        Row {
            x: 12; y: 200; spacing: 8
            Tile { width: 122; compact: true; text: "Copy again"; onClicked: preview.run("copy-file") }
            Tile { width: 128; compact: true; active: true; text: "Annotate"; onClicked: preview.run("edit-file") }
            Tile { width: 40; compact: true; glyphName: "󰅖"; Accessible.name: "Dismiss"; onClicked: preview.path = "" }
        }
    }
}
