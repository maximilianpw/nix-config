import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: panel
    readonly property string page: Desktop.page
    readonly property bool centered: ["session", "windows", "overview", "shortcuts"].includes(page)
    readonly property var titles: ({overview: "Workspaces", shortcuts: "Keyboard shortcuts", fleet: "Fleet & terminals",
        controls: "Control centre", calendar: "Calendar", audio: "Sound", network: "Network",
        bluetooth: "Bluetooth", power: "Power", media: "Now playing", system: "System",
        notifications: "Notifications", tray: "System tray", windows: "Windows", session: "Session"})
    visible: Object.keys(titles).includes(page) && !!Desktop.panelScreen
    onPageChanged: {
        scroll.contentY = 0;
        sheet.forceActiveFocus();
        if (page) reveal.restart();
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
    Rectangle {
        id: sheet
        width: Math.min(panel.page === "overview" ? 1100 : panel.page === "shortcuts" ? 740 : 420, parent.width - 20)
        height: Math.min(parent.height - 20, body.implicitHeight + 86)
        x: panel.centered || panel.page === "calendar" ? (parent.width - width) / 2 : parent.width - width - 10
        y: panel.centered ? (parent.height - height) / 2 : 10
        radius: 24
        color: Qt.alpha(Desktop.base, 0.97)
        border.color: Qt.alpha(Desktop.muted, 0.18)
        focus: true
        transformOrigin: panel.centered ? Item.Center : panel.page === "calendar" ? Item.Top : Item.TopRight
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
        Rectangle {
            x: 18; y: 29; width: 4; height: 15; radius: 2
            color: Desktop.stripe
        }
        Caption {
            x: 32; y: 16; height: 40; width: parent.width - 150
            font.pixelSize: 20; font.weight: Font.DemiBold
            text: panel.titles[panel.page] ?? ""
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 16; y: 18; spacing: 6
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
            x: 16; y: 66; width: parent.width - 32; height: parent.height - 84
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
