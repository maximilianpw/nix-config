import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: panel
    // Retain only the outgoing dropdown while its surface drains back into the bar.
    readonly property string requested: Object.keys(titles).includes(Desktop.page) ? Desktop.page : ""
    property string page: ""
    property real progress: 0
    readonly property bool centered: ["session", "windows", "overview", "shortcuts"].includes(page)
    readonly property bool dockedRight: !centered && !underClock(page)
    function underClock(name) { return name === "calendar" || name === "timer"; }
    // Let the toast overlap the curved neck until the dropdown has straightened.
    readonly property int dockedWidth: visible && dockedRight ? Math.round(sheet.width * liquid.ramp(0.1, 0.62)) : 0
    readonly property var titles: ({overview: "Workspaces", shortcuts: "Keyboard shortcuts", fleet: "Fleet & terminals",
        controls: "Quick controls", calendar: "Calendar", timer: "Clock", audio: "Sound", network: "Network",
        bluetooth: "Bluetooth", power: "Power", media: "Now playing", system: "System",
        notifications: "Notifications", tray: "System tray", windows: "Windows", session: "Session"})
    visible: page !== "" && !!Desktop.panelScreen
    mask: requested ? null : clickThrough
    Region { id: clickThrough }
    onRequestedChanged: {
        flow.stop();
        if (requested) {
            // Navigating within the same dropdown keeps its surface open.
            if (centered || underClock(page) !== underClock(requested)) progress = 0;
            page = requested;
            scroll.contentY = 0;
            if (page === "shortcuts") body.item.focusSearch();
            else sheet.forceActiveFocus();
            if (centered) {
                progress = 1;
                reveal.restart();
                return;
            }
            reveal.stop();
            sheet.scale = 1;
        } else if (centered || progress === 0) {
            page = "";
            progress = 0;
            return;
        }
        const target = requested ? 1 : 0;
        if (progress === target) return;
        flow.to = target;
        flow.duration = Math.round((requested ? 330 : 210) * Math.abs(target - progress));
        flow.start();
    }
    NumberAnimation {
        id: flow
        target: panel; property: "progress"
        onFinished: if (!panel.requested) panel.page = ""
    }
    screen: Desktop.panelScreen ?? Desktop.focusedScreen
    color: centered ? Qt.alpha(Desktop.base, 0.32) : "transparent"
    WlrLayershell.namespace: "desktop-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: requested ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal
    anchors { left: true; top: true; right: true; bottom: true }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: Desktop.page = ""
    }
    LiquidPanel {
        id: liquid
        visible: !panel.centered
        x: sheet.x; width: sheet.width; height: sheet.height
        progress: panel.progress; dockedRight: panel.dockedRight
    }
    Item {
        id: sheet
        width: Math.min(panel.page === "overview" ? 1100 : panel.page === "shortcuts" ? 740 : 388, parent.width - 12)
        height: Math.min(parent.height - 12, body.implicitHeight + 72)
        Behavior on height {
            enabled: panel.page === "notifications" && panel.progress === 1
            NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
        }
        x: panel.dockedRight ? parent.width - width : Math.round((parent.width - width) / 2)
        y: panel.centered ? Math.round((parent.height - height) / 2) : liquid.depth - height
        opacity: panel.centered ? 1 : liquid.contentOpacity
        enabled: !!panel.requested
        focus: true
        Squircle { anchors.fill: parent; visible: panel.centered; radius: 38; color: Desktop.base }
        NumberAnimation {
            id: reveal; target: sheet; property: "scale"; from: 0.96; to: 1
            duration: 180; easing.type: Easing.OutCubic
        }
        Keys.onEscapePressed: Desktop.page = ""
        Keys.onPressed: event => {
            if (!body.item || event.modifiers !== Qt.NoModifier) return;
            if (panel.page === "calendar") event.accepted = body.item.shortcut(event.key);
            if (event.isAutoRepeat) return;
            if (panel.page === "timer") event.accepted = body.item.shortcut(event.key);
            if (panel.page === "session") event.accepted = body.item.shortcut(event.text);
            if (panel.page === "overview" && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                event.accepted = true;
                body.item.focusWorkspace(event.key - Qt.Key_0);
            }
        }
        // Keep Escape available, but don't activate controls while they're invisible.
        MouseArea {
            anchors.fill: parent; acceptedButtons: Qt.AllButtons
            z: sheet.opacity < 0.5 ? 1 : 0
        }
        Caption {
            x: 22; y: 8; height: 40; width: actions.x - x - 8
            font.pixelSize: 21; font.weight: Font.DemiBold
            text: panel.titles[panel.page] ?? ""
        }
        Row {
            id: actions
            anchors.right: parent.right; anchors.rightMargin: 16; y: 11; spacing: 6
            Caption {
                visible: sheet.width > 330 && !panel.centered
                height: 34; width: Math.min(92, implicitWidth + 8); font.pixelSize: 13
                text: "•  " + Desktop.hostname; color: Desktop.muted
            }
            Tile {
                compact: true; width: 36
                glyphName: panel.page === "controls" ? "󰌌" : "󰕮"
                Accessible.name: panel.page === "controls" ? "Keyboard shortcuts" : "Control centre"
                onClicked: {
                    if (panel.page === "controls") Desktop.page = "shortcuts";
                    else Desktop.page = "controls";
                }
            }
            Tile {
                compact: true; width: 36; glyphName: "󰅖"; Accessible.name: "Close"
                onClicked: Desktop.page = ""
            }
        }
        Flickable {
            id: scroll
            x: 14; y: 56; width: parent.width - 28; height: parent.height - 70
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentHeight: body.implicitHeight
            ScrollBar.vertical: ScrollBar {}
            Loader {
                id: body
                width: scroll.width
                sourceComponent: {
                    switch (panel.page) {
                    case "": return null;
                    case "overview": return overview;
                    case "shortcuts": return shortcuts;
                    case "media": return media;
                    case "system": return systemPage;
                    case "fleet": return fleet;
                    case "controls": return dashboard;
                    case "calendar": return calendar;
                    case "timer": return timerPage;
                    case "session": return session;
                    case "notifications": return history;
                    case "tray": return tray;
                    default: return detail;
                    }
                }
                onLoaded: if (panel.progress === 1) enter.restart()
                ParallelAnimation {
                    id: enter
                    NumberAnimation { target: body; property: "opacity"; from: 0.5; to: 1; duration: 135 }
                    NumberAnimation { target: body; property: "y"; from: -7; to: 0; duration: 175; easing.type: Easing.OutCubic }
                }
            }
        }
    }
    Component { id: overview; Overview { availableHeight: panel.height - 110 } }
    Component { id: shortcuts; Shortcuts { availableHeight: panel.height - 110 } }
    Component { id: media; MediaPage {} }
    Component { id: systemPage; SystemPage {} }
    Component { id: fleet; FleetPage {} }
    Component { id: dashboard; Dashboard {} }
    Component { id: detail; Details { page: panel.page } }
    Component { id: calendar; CalendarPage {} }
    Component { id: timerPage; TimerPage {} }
    Component { id: session; SessionPage {} }
    Component { id: history; NotificationPage {} }
    Component { id: tray; TrayPage { host: panel } }
}
