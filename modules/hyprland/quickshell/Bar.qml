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
    readonly property bool islands: Desktop.layout === Desktop.Islands
    readonly property bool focusLayout: Desktop.layout === Desktop.Focus
    implicitHeight: islands ? 40 : focusLayout ? 44 : 32
    exclusiveZone: implicitHeight
    color: Desktop.layout === Desktop.Flush ? Desktop.base : "transparent"
    WlrLayershell.namespace: "desktop-bar"

    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var workspace: monitor?.activeWorkspace
    readonly property var network: Networking.devices.values.find(d => d.connected)
    readonly property var battery: UPower.displayDevice
    function open(name: string) { Desktop.panel(name, screen); }
    readonly property bool compact: width < 1100

    Rectangle {
        visible: bar.focusLayout
        anchors.fill: parent
        anchors.margins: 5
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        radius: 10
        color: Qt.alpha(Desktop.base, 0.96)
        border.color: Qt.alpha(Desktop.muted, 0.16)
    }

    component Launcher: BarButton {
        icon: ""
        hint: "Vicinae · Right-click for keybindings"
        foreground: Desktop.accent
        onClicked: Desktop.launch(["vicinae", "vicinae://toggle"])
        onAlternate: Desktop.launch(["keybinds-menu"])
    }

    component Group: Rectangle {
        default property alias buttons: row.data
        implicitWidth: row.width + 12
        implicitHeight: 32
        radius: 16
        color: bar.islands ? Qt.alpha(Desktop.base, 0.96) : "transparent"
        anchors.verticalCenter: parent.verticalCenter
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 2
        }
    }

    Group {
        id: workspaces
        x: bar.focusLayout ? (bar.width - width) / 2 : bar.islands ? 8 : 2
        visible: !bar.focusLayout || x + width + 6 < controls.x

        Launcher { visible: !bar.focusLayout }
        Repeater {
            model: 9
            BarButton {
                required property int index
                readonly property int number: index + 1
                readonly property var ws: Hyprland.workspaces.values.find(w => w.id === number)
                readonly property bool occupied: (ws?.toplevels.values.length ?? 0) > 0
                readonly property bool current: bar.workspace?.id === number
                selected: !bar.focusLayout && current
                visible: bar.focusLayout || !bar.compact || current || occupied
                label: bar.focusLayout ? "" : number
                implicitWidth: bar.focusLayout ? (current ? 32 : 20) : 26
                Behavior on implicitWidth { enabled: Desktop.motion; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Rectangle {
                    anchors.centerIn: parent
                    visible: bar.focusLayout
                    radius: 4
                    width: parent.current ? 26 : 7
                    height: 7
                    color: parent.current ? Desktop.accent : parent.occupied ? parent.foreground : Qt.alpha(Desktop.muted, 0.3)
                    Behavior on width { enabled: Desktop.motion; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }
                hint: "Workspace " + number + (ws?.monitor ? " · " + ws.monitor.name : "")
                foreground: ws?.urgent ? Desktop.alert : ws?.active ? Desktop.accent : occupied ? Desktop.text : Qt.alpha(Desktop.muted, 0.65)
                onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + number + " })")
            }
        }
    }

    Group {
        id: windowTitle
        anchors.left: bar.focusLayout ? clock.right : workspaces.right
        anchors.leftMargin: 6
        visible: !!bar.monitor?.focused && title.label !== "" && title.labelLimit > 80
        BarButton {
            id: title
            label: Hyprland.activeToplevel?.title ?? ""
            labelLimit: Math.max(0, Math.min(280, (bar.focusLayout ? workspaces.x : clock.x) - windowTitle.x - 42))
            hint: "Window switcher"
            onClicked: bar.open("windows")
        }
    }

    SystemClock { id: time; precision: SystemClock.Minutes }
    Group {
        id: clock
        x: bar.focusLayout ? 12 : (bar.width - width) / 2
        visible: controls.x > x + width + 6 && (bar.focusLayout || workspaces.x + workspaces.width < x - 6)
        Launcher { visible: bar.focusLayout }
        BarButton {
            label: Qt.formatDateTime(time.date, bar.compact ? "HH:mm" : "ddd d MMM   ·   HH:mm")
            hint: "Calendar · Right-click to cycle bar layouts"
            onClicked: bar.open("calendar")
            onAlternate: Desktop.cycleLayout()
        }
    }

    Group {
        id: controls
        anchors.right: parent.right
        anchors.rightMargin: bar.islands ? 8 : bar.focusLayout ? 12 : 2

        BarButton {
            visible: !!Desktop.player?.isPlaying && !bar.compact
            icon: "󰎈"
            label: labelLimit ? Desktop.player?.trackTitle ?? "" : ""
            labelLimit: bar.width >= 1500 ? 120 : 0
            hint: "Media · Right-click to pause"
            onClicked: bar.open("media")
            onAlternate: Desktop.player?.togglePlaying()
        }
        BarButton {
            visible: !!Desktop.recording.status.text
            label: "● REC"
            foreground: Desktop.alert
            hint: "Stop recording"
            onClicked: Quickshell.execDetached(["systemctl", "--user", "stop", "screen-record.service"])
        }
        BarButton {
            visible: Number.isFinite(Desktop.cpuTemperature)
            icon: ""
            label: Desktop.cpuTemperature + "°C"
            foreground: Desktop.cpuTemperature >= 90 ? Desktop.alert : Desktop.text
            hint: "CPU package temperature · System monitor"
            onClicked: bar.open("system")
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
            hint: "Audio · Scroll for volume · Right-click for mixer"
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
            foreground: Desktop.accent
            hint: "Control centre · Middle-click for night light · Right-click for power menu"
            onMiddleClicked: Quickshell.execDetached(["desktop-toggle", "nightlight"])
            onClicked: bar.open("controls")
            onAlternate: bar.open("session")
        }
    }
}
