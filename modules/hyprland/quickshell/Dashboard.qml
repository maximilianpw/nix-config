import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.UPower

Column {
    id: root
    spacing: 12
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi)
    readonly property var connected: wifi?.networks.values.find(n => n.connected)
    SystemClock { id: clock; precision: SystemClock.Minutes }

    Tile {
        id: dateButton
        width: root.width; height: 96
        Accessible.name: "Calendar"
        onClicked: Desktop.page = "calendar"
        background: Rectangle {
            radius: 12; color: Desktop.card
            Image {
                anchors.fill: parent
                anchors.margins: 1
                source: Qt.resolvedUrl("wallpapers/futuristic-journey-simon-stalenhag.jpg")
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 800
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Desktop.card }
                        GradientStop { position: 0.26; color: Qt.alpha(Desktop.card, 0.9) }
                        GradientStop { position: 0.7; color: Qt.alpha(Desktop.card, 0.08) }
                    }
                }
            }
            Rectangle {
                anchors.fill: parent; anchors.margins: -6; radius: 18; color: "transparent"
                border.width: 7; border.color: Desktop.base
            }
            Rectangle {
                anchors.fill: parent; radius: 12; color: "transparent"
                border.width: dateButton.visualFocus ? 2 : dateButton.hovered ? 1 : 0; border.color: Desktop.accent
            }
        }
        contentItem: Column {
            leftPadding: 16; topPadding: 12
            Caption { mono: true; color: Desktop.text; font.pixelSize: 33; text: Qt.formatDateTime(clock.date, "HH:mm") }
            Caption { text: Qt.formatDateTime(clock.date, "dddd, d MMMM"); color: Desktop.text }
        }
    }

    component SwitchTile: Tile {
        width: (root.width - 8) / 2
        detail: active ? "On" : "Off"
    }
    Grid {
        columns: 2; spacing: 8
        SwitchTile {
            glyphName: "󰖩"; text: "Network"; active: Networking.wifiEnabled && !!root.wifi
            detail: (root.connected?.name ?? (active ? "Wi-Fi on" : "Connections")) + "  ›"
            onClicked: Desktop.page = "network"
        }
        SwitchTile {
            glyphName: ""; text: "Bluetooth"; active: root.adapter?.enabled ?? false
            detail: (root.adapter?.devices.values.find(d => d.connected)?.name ?? (active ? "On" : "Off")) + "  ›"
            onClicked: Desktop.page = "bluetooth"
        }
        SwitchTile {
            glyphName: "⠿"; text: "Tailscale"; active: Desktop.tailscale.status.class === "connected"
            detail: active ? "Connected  ›" : "Manage  ›"
            onClicked: Desktop.launch(["desktop-tailscale", "menu"])
        }
        SwitchTile { glyphName: "󰂛"; text: "Do not disturb"; active: Desktop.dnd; onClicked: Desktop.dnd = !Desktop.dnd }
        SwitchTile {
            glyphName: "󰖔"; text: "Night light"; active: Desktop.nightlight.status.class === "on"
            onClicked: Quickshell.execDetached(["desktop-toggle", "nightlight"])
        }
        SwitchTile {
            glyphName: "󰅶"; text: "Stay awake"; active: Desktop.idle.status.class === "awake"
            detail: active ? "On" : "Off  ·  2 hours"
            onClicked: Quickshell.execDetached(["desktop-toggle", "idle"])
        }
    }
    Row {
        width: parent.width; spacing: 8
        Tile {
            width: (parent.width - 8) / 2; compact: true
            glyphName: ""; text: Number.isFinite(Desktop.cpuTemperature) ? "CPU   " + Desktop.cpuTemperature + " °C" : "System"
            danger: Desktop.cpuTemperature >= 90
            onClicked: Desktop.page = "system"
        }
        Tile {
            width: (parent.width - 8) / 2; compact: true
            glyphName: "󰁹"; text: UPower.displayDevice?.isPresent ? "Battery   " + Math.round(UPower.displayDevice.percentage * 100) + "%" : "AC power"
            onClicked: Desktop.page = "power"
        }
    }
    Levels { width: parent.width }
    Row {
        width: parent.width; spacing: 8; visible: !!Desktop.player
        Tile {
            width: parent.width - 66; height: 58
            glyphName: "󰎈"; text: Desktop.player?.trackTitle || "Now playing"
            detail: Desktop.player?.trackArtist || Desktop.player?.identity || ""
            onClicked: Desktop.page = "media"
        }
        Tile {
            width: 58; height: 58; active: !!Desktop.player?.isPlaying
            enabled: !!Desktop.player?.canTogglePlaying
            Accessible.name: active ? "Pause" : "Play"
            glyphName: active ? "󰏤" : "󰐊"
            onClicked: Desktop.player.togglePlaying()
        }
    }
    Row {
        width: parent.width; spacing: 8
        Tile {
            glyphName: "󰂚"; text: "Notifications"; active: Notices.unread
            width: parent.width - 4 * 52
            onClicked: Desktop.page = "notifications"
        }
        Tile { width: 44; glyphName: "󰆍"; Accessible.name: "Fleet and terminals"; onClicked: Desktop.page = "fleet" }
        Tile { width: 44; glyphName: "󰕾"; Accessible.name: "Sound"; onClicked: Desktop.page = "audio" }
        Tile { width: 44; glyphName: "󰅃"; Accessible.name: "Tray"; onClicked: Desktop.page = "tray" }
        Tile { width: 44; glyphName: "󰐥"; Accessible.name: "Power menu"; onClicked: Desktop.page = "session" }
    }
}
