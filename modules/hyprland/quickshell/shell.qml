import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
    IpcHandler {
        target: "bar"
        function refresh(feature: string): void { Desktop.refresh(feature); }
        function panel(page: string): void { Desktop.panel(page); }
        function screenshot(path: string): void { preview.show(path); }
        function osd(kind: string): void { Desktop.showOsd(kind); }
        function toggleDnd(): void { TimeTools.toggleDnd(); }
        function dismiss(): void { Notices.hideAll(); }
        function clear(): void { Notices.clear(); }
        function invoke(): void { Notices.invokeLatest(); }
    }

    Variants {
        model: Quickshell.screens
        Scope {
            required property var modelData
            id: output
            PanelWindow {
                screen: output.modelData
                WlrLayershell.namespace: "desktop-wallpaper"
                WlrLayershell.layer: WlrLayer.Background
                exclusionMode: ExclusionMode.Ignore
                anchors { left: true; right: true; top: true; bottom: true }
                color: Desktop.base
                Image {
                    anchors.fill: parent
                    anchors.margins: Desktop.frame
                    // Match the window gap below the bar too, or a strip with its own corner curve shows above tiled windows.
                    anchors.topMargin: Desktop.barHeight + Desktop.frame
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    source: Qt.resolvedUrl("wallpapers/futuristic-journey-simon-stalenhag" + (width > height * 1.9 ? "-wide" : "") + ".jpg")
                    Squircle { anchors.fill: parent; inverted: true; color: Desktop.base; radius: 30 }
                }
            }
            Bar { screen: output.modelData }
        }
    }

    DesktopPanel { id: desktopPanel }
    Feedback { panelInset: desktopPanel.screen === Desktop.focusedScreen ? desktopPanel.dockedWidth : 0 }
    CapturePreview { id: preview }
}
