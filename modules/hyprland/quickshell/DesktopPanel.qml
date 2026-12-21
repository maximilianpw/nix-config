import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: panel
    readonly property string page: Desktop.page
    readonly property bool centered: page === "session" || page === "windows"
    readonly property var titles: ({controls: "Control centre", calendar: "Calendar", audio: "Sound", network: "Network",
        bluetooth: "Bluetooth", power: "Power", media: "Now playing", system: "System", settings: "Desktop",
        notifications: "Notifications", tray: "System tray", windows: "Windows", session: "Session"})
    visible: Object.keys(titles).includes(page) && !!Desktop.panelScreen
    onPageChanged: {
        scroll.contentY = 0;
        sheet.forceActiveFocus();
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
        width: Math.min(420, parent.width - 20)
        height: Math.min(parent.height - 20, body.implicitHeight + 86)
        x: panel.centered || panel.page === "calendar" && Desktop.layout !== Desktop.Focus ? (parent.width - width) / 2
            : panel.page === "calendar" ? 10 : parent.width - width - 10
        y: panel.centered ? (parent.height - height) / 2 : 10
        radius: 24
        color: Qt.alpha(Desktop.base, 0.97)
        border.color: Qt.alpha(Desktop.muted, 0.18)
        focus: true
        Keys.onEscapePressed: Desktop.page = ""
        Keys.onPressed: event => {
            if (panel.page === "session" && body.item && !event.isAutoRepeat && event.modifiers === Qt.NoModifier)
                event.accepted = body.item.shortcut(event.text);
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
                glyphName: panel.page === "controls" ? "󰒓" : "󰕮"
                Accessible.name: panel.page === "controls" ? "Desktop settings" : "Control centre"
                onClicked: Desktop.page = panel.page === "controls" ? "settings" : "controls"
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
                    if (Desktop.motion) enter.restart();
                }
                ParallelAnimation {
                    id: enter
                    NumberAnimation { target: body; property: "opacity"; from: 0.5; to: 1; duration: 135 }
                    NumberAnimation { target: body; property: "y"; from: -7; to: 0; duration: 175; easing.type: Easing.OutCubic }
                }
            }
        }
    }
    Component { id: dashboard; Dashboard {} }
    Component { id: detail; Details {} }
    Component { id: calendar; CalendarPage {} }
    Component { id: session; SessionPage {} }
    Component { id: history; NotificationPage {} }
    Component { id: tray; TrayPage { host: panel } }
}
