import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: panel
    readonly property string page: Desktop.page
    readonly property bool centered: ["session", "windows", "overview", "shortcuts"].includes(page)
    readonly property bool dockedRight: !centered && page !== "calendar"
    readonly property var titles: ({overview: "Workspaces", shortcuts: "Keyboard shortcuts", fleet: "Fleet & terminals",
        controls: "Quick controls", calendar: "Calendar", audio: "Sound", network: "Network",
        bluetooth: "Bluetooth", power: "Power", media: "Now playing", system: "System",
        notifications: "Notifications", tray: "System tray", windows: "Windows", session: "Session"})
    visible: Object.keys(titles).includes(page) && !!Desktop.panelScreen
    onPageChanged: {
        scroll.contentY = 0;
        sheet.forceActiveFocus();
        if (centered) reveal.restart();
        else { reveal.stop(); sheet.scale = 1; }
    }
    screen: Desktop.panelScreen ?? Desktop.focusedScreen
    color: centered ? Qt.alpha(Desktop.base, 0.32) : "transparent"
    WlrLayershell.namespace: "desktop-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Normal
    anchors { left: true; top: true; right: true; bottom: true }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: Desktop.page = ""
    }
    // Concave joins continue the bar into a dropdown without covering its hit targets.
    component Join: Shape {
        id: join
        width: 30; height: width
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Desktop.base; strokeWidth: -1
            startX: 0; startY: 0
            PathLine { x: join.width; y: 0 }
            PathCubic {
                control1X: join.width * Desktop.cornerInset; control1Y: 0
                control2X: 0; control2Y: join.height * Desktop.cornerInset
                x: 0; y: join.height
            }
            PathLine { x: 0; y: 0 }
        }
    }
    Squircle {
        id: sheet
        width: Math.min(panel.page === "overview" ? 1100 : panel.page === "shortcuts" ? 740 : 388, parent.width - 12)
        height: Math.min(parent.height - 12, body.implicitHeight + 72)
        x: panel.dockedRight ? parent.width - width : Math.round((parent.width - width) / 2)
        y: panel.centered ? Math.round((parent.height - height) / 2) : 0
        radius: 38; color: Desktop.base
        flushTop: !panel.centered
        flushRight: panel.dockedRight
        focus: true
        Join { visible: !panel.centered; x: -width; rotation: 90 }
        Join { visible: panel.dockedRight; x: parent.width - width; y: parent.height; rotation: 90 }
        Join { visible: panel.page === "calendar"; x: parent.width }
        NumberAnimation {
            id: reveal; target: sheet; property: "scale"; from: 0.96; to: 1
            duration: 180; easing.type: Easing.OutCubic
        }
        Keys.onEscapePressed: Desktop.page = ""
        Keys.onPressed: event => {
            if (!body.item || event.isAutoRepeat || event.modifiers !== Qt.NoModifier) return;
            if (panel.page === "session") event.accepted = body.item.shortcut(event.text);
            if (panel.page === "overview" && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                event.accepted = true;
                body.item.focusWorkspace(event.key - Qt.Key_0);
            }
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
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
                    case "session": return session;
                    case "notifications": return history;
                    case "tray": return tray;
                    default: return detail;
                    }
                }
                onLoaded: {
                    scroll.contentY = 0;
                    sheet.forceActiveFocus();
                    if (panel.page === "shortcuts") item.focusSearch();
                    enter.restart();
                }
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
    Component { id: detail; Details {} }
    Component { id: calendar; CalendarPage {} }
    Component { id: session; SessionPage {} }
    Component { id: history; NotificationPage {} }
    Component { id: tray; TrayPage { host: panel } }
}
