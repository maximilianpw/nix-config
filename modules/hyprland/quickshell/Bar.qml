import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.UPower

PanelWindow {
    id: bar

    anchors { left: true; top: true; right: true }
    implicitHeight: 32
    exclusiveZone: implicitHeight
    color: Desktop.base
    WlrLayershell.namespace: "desktop-bar"

    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var workspace: monitor?.activeWorkspace
    readonly property var network: Networking.devices.values.find(d => d.connected)
    readonly property var battery: UPower.displayDevice
    function open(name: string) { Desktop.panel(name, screen); }
    readonly property bool compact: width < 1100

    Row {
        id: workspaces
        x: 8; spacing: 2
        anchors.verticalCenter: parent.verticalCenter
        BarButton {
            icon: ""
            hint: "Vicinae · Right-click for keybindings"
            foreground: Desktop.accent
            onClicked: Desktop.launch(["vicinae", "vicinae://toggle"])
            onAlternate: bar.open("shortcuts")
        }
        Repeater {
            id: tabs
            model: 9
            BarButton {
                required property int index
                readonly property int number: index + 1
                readonly property var ws: Hyprland.workspaces.values.find(w => w.id === number)
                readonly property bool occupied: (ws?.toplevels.values.length ?? 0) > 0
                readonly property bool current: bar.workspace?.id === number
                selected: current
                visible: !bar.compact || current || occupied
                label: number
                implicitWidth: 26
                hint: "Workspace " + number + (ws?.monitor ? " · " + ws.monitor.name : "") + " · Right-click for overview"
                foreground: ws?.urgent ? Desktop.alert : ws?.active ? Desktop.accent : occupied ? Desktop.text : Qt.alpha(Desktop.muted, 0.65)
                onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + number + " })")
                onAlternate: bar.open("overview")
            }
        }
    }

    Rectangle {
        readonly property var tab: tabs.count > 0 ? tabs.itemAt((bar.workspace?.id ?? 0) - 1) : null
        visible: !!tab
        x: workspaces.x + (tab?.x ?? 0) + 5
        width: 16; height: 2; radius: 1
        anchors.bottom: parent.bottom
        color: Desktop.accent
        Behavior on x { NumberAnimation { duration: 165; easing.type: Easing.OutCubic } }
    }

    BarButton {
        id: title
        anchors.left: workspaces.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 12
        visible: !!bar.monitor?.focused && label !== "" && labelLimit > 80
        label: Hyprland.activeToplevel?.title ?? ""
        labelLimit: Math.max(0, Math.min(280, clock.x - x - 24))
        hint: "Window switcher · Right-click for overview"
        onClicked: bar.open("windows")
        onAlternate: bar.open("overview")
    }

    SystemClock { id: time; precision: SystemClock.Minutes }
    BarButton {
        id: clock
        anchors.centerIn: parent
        visible: controls.x > x + width + 6 && workspaces.x + workspaces.width < x - 6
        label: Desktop.resizing ? (bar.compact ? "RESIZE" : "RESIZE   ·   H J K L   ·   Esc") : Qt.formatDateTime(time.date, bar.compact ? "HH:mm" : "ddd d MMM   ·   HH:mm")
        hint: "Calendar"
        onClicked: bar.open("calendar")
    }

    Row {
        id: controls
        spacing: 2
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter

        BarButton {
            visible: !!Desktop.player?.isPlaying && !bar.compact
            icon: "󰎈"
            label: labelLimit ? Desktop.player?.trackTitle ?? "" : ""
            labelLimit: bar.width >= 1500 ? 120 : 0
            hint: "Media · Right-click to pause"
            onClicked: bar.open("media")
            onAlternate: if (Desktop.player?.canTogglePlaying) Desktop.player.togglePlaying()
        }
        BarButton {
            visible: !!Desktop.recording.status.text
            label: "● " + (Desktop.recording.status.mic ? "MIC " : "REC ") + Desktop.elapsed
            foreground: Desktop.alert
            hint: "Stop recording"
            onClicked: Quickshell.execDetached(["systemctl", "--user", "stop", "screen-record.service"])
        }
        BarButton {
            visible: Number.isFinite(Desktop.cpuTemperature)
            icon: ""
            label: Desktop.cpuTemperature + "°C"
            foreground: Desktop.cpuTemperature >= 90 ? Desktop.alert : Desktop.text
            hint: "System · Right-click for btop"
            onClicked: bar.open("system")
            onAlternate: Desktop.launch(["tui-popup", "btop"])
        }
        BarButton {
            visible: Desktop.capturing
            icon: "󰍬"
            foreground: Desktop.alert
            hint: "PipeWire capture active"
            onClicked: bar.open("audio")
        }
        BarButton {
            visible: Desktop.nightlight.status.class === "on"
            icon: "󰖔"
            hint: Desktop.nightlight.status.tooltip ?? ""
            onClicked: Quickshell.execDetached(["desktop-toggle", "nightlight"])
        }
        BarButton {
            visible: Desktop.idle.status.class === "awake"
            icon: "󰅶"
            hint: Desktop.idle.status.tooltip ?? ""
            onClicked: Quickshell.execDetached(["desktop-toggle", "idle"])
        }
        BarButton {
            icon: ""
            hint: "System tray"
            onClicked: bar.open("tray")
        }
        BarButton {
            icon: "⠿"
            foreground: Desktop.tailscale.status.class === "connected" ? Desktop.accent : Desktop.muted
            hint: Desktop.tailscale.status.tooltip ?? "Tailscale"
            onClicked: Desktop.launch(["desktop-tailscale", "menu"])
            onAlternate: Desktop.launch(["desktop-tailscale", "toggle"])
        }
        BarButton {
            icon: !bar.network ? "󰖪" : bar.network.type === DeviceType.Wifi ? "󰖩" : "󰈀"
            hint: "Network · Right-click for tools"
            onClicked: bar.open("network")
            onAlternate: Desktop.launch(["desktop-network", "menu"])
        }
        BarButton {
            icon: Bluetooth.defaultAdapter?.enabled ? "󰂯" : "󰂲"
            hint: "Bluetooth"
            onClicked: bar.open("bluetooth")
            onAlternate: Desktop.launch(["tui-popup", "bluetui"])
        }
        BarButton {
            icon: Desktop.audio?.muted || !Desktop.audio ? "󰖁" : "󰕾"
            hint: "Audio · Scroll for volume · Middle-click to mute · Right-click for mixer"
            onMiddleClicked: {
                if (!Desktop.audio) return;
                Desktop.audio.muted = !Desktop.audio.muted;
                Desktop.showOsd("volume");
            }
            onClicked: bar.open("audio")
            onAlternate: Desktop.launch(["tui-popup", "wiremix"])
            onScrolled: steps => {
                if (!Desktop.audio) return;
                Desktop.audio.volume = Math.max(0, Math.min(1, Desktop.audio.volume + steps * 0.05));
                Desktop.showOsd("volume");
            }
        }
        BarButton {
            visible: bar.battery.isPresent
            icon: UPower.onBattery ? "󰁹" : "󰂄"
            label: Math.round(bar.battery.percentage * 100) + "%"
            foreground: UPower.onBattery && bar.battery.percentage < 0.2 ? Desktop.alert : Desktop.text
            hint: "Power · Right-click to toggle staying awake"
            onClicked: bar.open("power")
            onAlternate: Quickshell.execDetached(["desktop-toggle", "idle"])
        }
        BarButton {
            icon: Desktop.dnd ? "󰂛" : "󰂚"
            foreground: Notices.unread ? Desktop.accent : Desktop.text
            hint: "Notifications · Right-click for do not disturb"
            onClicked: bar.open("notifications")
            onAlternate: Desktop.dnd = !Desktop.dnd
        }
        BarButton {
            icon: "󰒓"
            selected: Desktop.page === "controls" && Desktop.panelScreen === bar.screen
            foreground: Desktop.accent
            hint: "Control centre · Middle-click for night light · Right-click for power menu"
            onMiddleClicked: Quickshell.execDetached(["desktop-toggle", "nightlight"])
            onClicked: bar.open("controls")
            onAlternate: bar.open("session")
        }
    }
}
