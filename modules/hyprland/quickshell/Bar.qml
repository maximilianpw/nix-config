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
    implicitHeight: Desktop.barHeight
    exclusiveZone: implicitHeight
    color: Desktop.base
    WlrLayershell.namespace: "desktop-bar"

    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var workspace: monitor?.activeWorkspace
    readonly property var network: Networking.devices.values.find(d => d.connected)
    readonly property var battery: UPower.displayDevice
    function open(name: string) { Desktop.panel(name, screen); }
    readonly property bool compact: width < 1100
    readonly property string openPage: Desktop.panelScreen === screen ? Desktop.page : ""

    property BarButton hintTarget
    component Button: BarButton {
        onHoveredChanged: {
            if (hovered) bar.hintTarget = this;
            else if (bar.hintTarget === this) bar.hintTarget = null;
        }
    }
    // A Qt tooltip is constrained to the bar and can steal the click it describes.
    Timer {
        id: delay
        interval: 450
        running: !!bar.hintTarget && Desktop.page === ""
    }
    PanelWindow {
        screen: bar.screen
        visible: !!bar.hintTarget && !delay.running && Desktop.page === ""
        anchors { left: true; top: true }
        margins.top: 6
        margins.left: {
            const item = bar.hintTarget;
            if (!item) return 0;
            const center = item.mapToItem(bar.contentItem, item.width / 2, 0).x;
            return Math.round(Math.max(8, Math.min(center - implicitWidth / 2, bar.width - implicitWidth - 8)));
        }
        exclusionMode: ExclusionMode.Normal
        WlrLayershell.namespace: "desktop-hint"
        WlrLayershell.layer: WlrLayer.Overlay
        color: "transparent"; mask: Region {}
        implicitWidth: Math.min(bar.width - 16, hint.implicitWidth + 26)
        implicitHeight: 34
        Squircle { anchors.fill: parent; radius: 16; color: Desktop.base }
        Caption {
            id: hint
            anchors.centerIn: parent; width: parent.width - 24
            horizontalAlignment: Text.AlignHCenter; font.pixelSize: 13
            text: bar.hintTarget?.hint ?? ""
        }
    }

    Row {
        id: workspaces
        x: 10; spacing: 2
        anchors.verticalCenter: parent.verticalCenter
        Button {
            icon: ""
            hint: "Vicinae · Right-click for keybindings"
            foreground: Desktop.accent
            onClicked: Desktop.launch(["vicinae", "vicinae://toggle"])
            onAlternate: bar.open("shortcuts")
        }
        Repeater {
            model: 9
            Button {
                required property int index
                readonly property int number: index + 1
                readonly property var ws: Hyprland.workspaces.values.find(w => w.id === number)
                readonly property bool occupied: (ws?.toplevels.values.length ?? 0) > 0
                readonly property bool current: bar.workspace?.id === number
                filled: current
                visible: !bar.compact || current || occupied
                label: current || hovered ? number : ""
                implicitWidth: current ? 30 : 20
                Behavior on implicitWidth { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Rectangle {
                    anchors.centerIn: parent
                    visible: parent.label === ""; width: 7; height: 7; radius: 4
                    color: parent.foreground
                }
                hint: "Workspace " + number + (ws?.monitor ? " · " + ws.monitor.name : "") + " · Right-click for overview"
                foreground: ws?.urgent ? Desktop.alert : ws?.active ? Desktop.accent : occupied ? Desktop.text : Qt.alpha(Desktop.muted, 0.65)
                onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + number + " })")
                onAlternate: bar.open("overview")
            }
        }
    }

    Button {
        id: title
        anchors.left: workspaces.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 12
        visible: !!bar.monitor?.focused && label !== "" && labelLimit > 80
        label: Hyprland.activeToplevel?.title ?? ""
        labelLimit: Math.max(0, Math.min(280, clock.x - x - (TimeTools.active ? 44 : 24)))
        hint: "Window switcher · Right-click for overview"
        onClicked: bar.open("windows")
        onAlternate: bar.open("overview")
    }

    SystemClock { id: time; precision: SystemClock.Minutes }
    Button {
        id: clock
        anchors.centerIn: parent
        visible: controls.x > x + width + 6 && workspaces.x + workspaces.width < x - (TimeTools.active ? 25 : 6)
        label: Desktop.resizing ? (bar.compact ? "RESIZE" : "RESIZE   ·   H J K L   ·   Esc") : Qt.formatDateTime(time.date, bar.compact ? "HH:mm" : "ddd d MMM   ·   HH:mm")
        selected: bar.openPage === "calendar" || bar.openPage === "timer"
        hint: (TimeTools.active ? TimeTools.display + "  ·  " : "") + "Calendar · Right-click for timer and stopwatch"
        onClicked: bar.open("calendar")
        onAlternate: bar.open("timer")
        TimeRing {
            visible: TimeTools.active; width: 16; height: 16
            anchors.right: parent.left; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter
        }
    }

    Row {
        id: controls
        spacing: 2
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter

        Button {
            id: attention
            visible: LocalAgents.waiting > 0 || LocalAgents.working > 0
            selected: bar.openPage === "fleet"
            implicitWidth: LocalAgents.waiting ? 46 : 26
            Behavior on implicitWidth { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            hint: LocalAgents.waiting + " waiting · " + LocalAgents.working + " running · Fleet & terminals"
            onClicked: bar.open("fleet")
            Row {
                anchors.centerIn: parent; spacing: 5
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    id: pulse
                    width: 7; height: 7; radius: 4; color: LocalAgents.waiting ? Desktop.alert : Desktop.accent
                    SequentialAnimation on opacity {
                        running: attention.visible && !LocalAgents.waiting; loops: Animation.Infinite
                        NumberAnimation { from: 1; to: 0.35; duration: 1050; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 1050; easing.type: Easing.InOutSine }
                        onStopped: pulse.opacity = 1
                    }
                }
                Caption { visible: LocalAgents.waiting > 0; text: LocalAgents.waiting; color: Desktop.alert; font.pixelSize: 13 }
            }
        }
        Button {
            visible: !!Desktop.player?.isPlaying && !bar.compact
            icon: "󰎈"
            label: labelLimit ? Desktop.player?.trackTitle ?? "" : ""
            labelLimit: bar.width >= 1500 ? 120 : 0
            hint: "Media · Right-click to pause"
            onClicked: bar.open("media")
            onAlternate: if (Desktop.player?.canTogglePlaying) Desktop.player.togglePlaying()
        }
        Button {
            visible: !!Desktop.recording.status.text
            label: "● " + (Desktop.recording.status.mic ? "MIC " : "REC ") + Desktop.elapsed
            foreground: Desktop.alert
            hint: "Stop recording"
            onClicked: Quickshell.execDetached(["systemctl", "--user", "stop", "screen-record.service"])
        }
        Button {
            visible: Number.isFinite(Desktop.cpuTemperature)
            icon: "󰓅"
            label: Desktop.cpuTemperature + "°"
            selected: bar.openPage === "system"
            foreground: Desktop.cpuTemperature >= 90 ? Desktop.alert : Desktop.text
            hint: "System · Right-click for btop"
            onClicked: bar.open("system")
            onAlternate: Desktop.launch(["tui-popup", "btop"])
        }
        Button {
            visible: Desktop.capturing
            icon: "󰍬"
            foreground: Desktop.alert
            hint: "PipeWire capture active"
            onClicked: bar.open("audio")
        }
        Button {
            visible: Desktop.nightlight.status.class === "on"
            icon: "󰖔"
            hint: Desktop.nightlight.status.tooltip ?? ""
            onClicked: Quickshell.execDetached(["desktop-toggle", "nightlight"])
        }
        Button {
            visible: Desktop.idle.status.class === "awake"
            icon: "󰅶"
            hint: Desktop.idle.status.tooltip ?? ""
            onClicked: Quickshell.execDetached(["desktop-toggle", "idle"])
        }
        Button {
            icon: ""
            hint: "System tray"
            onClicked: bar.open("tray")
        }
        Button {
            icon: "⠿"
            foreground: Desktop.tailscale.status.class === "connected" ? Desktop.accent : Desktop.muted
            hint: Desktop.tailscale.status.tooltip ?? "Tailscale"
            onClicked: Desktop.launch(["desktop-tailscale", "menu"])
            onAlternate: Desktop.launch(["desktop-tailscale", "toggle"])
        }
        Button {
            icon: !bar.network ? "󰖪" : bar.network.type === DeviceType.Wifi ? "󰖩" : "󰈀"
            hint: "Network · Right-click for tools"
            onClicked: bar.open("network")
            onAlternate: Desktop.launch(["desktop-network", "menu"])
        }
        Button {
            icon: Bluetooth.defaultAdapter?.enabled ? "󰂯" : "󰂲"
            hint: "Bluetooth"
            onClicked: bar.open("bluetooth")
            onAlternate: Desktop.launch(["tui-popup", "bluetui"])
        }
        Button {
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
        Button {
            visible: bar.battery.isPresent
            icon: UPower.onBattery ? "󰁹" : "󰂄"
            label: Math.round(bar.battery.percentage * 100) + "%"
            foreground: UPower.onBattery && bar.battery.percentage < 0.2 ? Desktop.alert : Desktop.text
            hint: "Power · Right-click to toggle staying awake"
            onClicked: bar.open("power")
            onAlternate: Quickshell.execDetached(["desktop-toggle", "idle"])
        }
        Button {
            icon: Desktop.dnd ? "󰂛" : "󰂚"
            foreground: Notices.unread ? Desktop.accent : Desktop.text
            hint: "Notifications · Right-click for do not disturb"
            onClicked: bar.open("notifications")
            onAlternate: TimeTools.toggleDnd()
        }
        Button {
            icon: "󰒓"
            selected: bar.openPage === "controls"
            foreground: Desktop.accent
            hint: "Control centre · Middle-click for night light · Right-click for power menu"
            onMiddleClicked: Quickshell.execDetached(["desktop-toggle", "nightlight"])
            onClicked: bar.open("controls")
            onAlternate: bar.open("session")
        }
    }
}
