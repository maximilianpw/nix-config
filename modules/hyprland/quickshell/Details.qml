import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Column {
    id: root
    spacing: 8
    readonly property string page: Desktop.page
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var battery: UPower.displayDevice

    component Entry: Tile { width: root.width }
    component Section: Caption { width: root.width; mono: true; height: 24 }

    Column {
        visible: root.page === "settings"; spacing: 8
        Section { text: "BAR LAYOUT" }
        Row {
            spacing: 8
            Repeater {
                model: ["Islands", "Flush", "Focus"]
                Tile {
                    required property int index
                    required property string modelData
                    width: (root.width - 16) / 3; text: modelData
                    active: Desktop.layout === index
                    onClicked: Desktop.layout = index
                }
            }
        }
        Section { text: "COLOUR & MOTION" }
        Entry {
            glyphName: "󰏘"; text: "Accent"; detail: Desktop.cool ? "Glacier blue" : "Aircraft sage"; active: true
            onClicked: Desktop.cool = !Desktop.cool
        }
        Entry { glyphName: "󰉶"; text: "Animations"; active: Desktop.motion; detail: active ? "On" : "Off"; onClicked: Desktop.motion = !Desktop.motion }
        Entry { glyphName: "󰌌"; text: "Keyboard shortcuts"; onClicked: Desktop.launch(["keybinds-menu"]) }
        Entry { glyphName: "󰃭"; text: "Calendar accounts"; onClicked: Desktop.launch(["dcal", "show"]) }
    }

    Column {
        visible: root.page === "network"; spacing: 8
        Entry {
            glyphName: "󰖩"; text: "Wi-Fi"; detail: active ? "On" : "Off"
            active: Networking.wifiEnabled; enabled: Networking.wifiHardwareEnabled
            onClicked: Networking.wifiEnabled = !active
        }
        Repeater {
            model: parent.visible ? Networking.devices : null
            Entry {
                required property var modelData
                text: modelData.name; active: modelData.connected
                detail: modelData.networks.values.find(n => n.connected)?.name || (active ? "Connected" : "Disconnected")
                onClicked: Desktop.launch(["desktop-network", "details"])
            }
        }
        Entry { glyphName: "󰤨"; text: "Join a network"; onClicked: Desktop.launch(["tui-popup", "wifitui"]) }
        Entry { glyphName: "󰒓"; text: "Edit connections"; onClicked: Desktop.launch(["desktop-network", "editor"]) }
        Entry { glyphName: "⠿"; text: "Tailscale"; onClicked: Desktop.launch(["desktop-tailscale", "menu"]) }
    }

    Column {
        visible: root.page === "bluetooth"; spacing: 8
        Entry {
            glyphName: ""; text: "Bluetooth"; active: root.adapter?.enabled ?? false
            detail: root.adapter ? (active ? "On" : "Off") : "No adapter"; enabled: !!root.adapter
            onClicked: root.adapter.enabled = !active
        }
        Repeater {
            model: parent.visible ? root.adapter?.devices.values.filter(d => d.paired) ?? [] : []
            Entry {
                required property var modelData
                text: modelData.name; active: modelData.connected
                detail: active ? "Connected  ·  Disconnect" : "Connect"
                enabled: root.adapter?.enabled ?? false
                onClicked: modelData.connected = !active
            }
        }
        Entry { text: "Pair or manage devices"; onClicked: Desktop.launch(["blueman-manager"]) }
    }

    Column {
        visible: root.page === "audio"; spacing: 8
        Levels { width: root.width; input: true; backlight: false }
        Section { text: "OUTPUT & INPUT" }
        Repeater {
            model: parent.visible ? Pipewire.nodes.values.filter(n => n.audio && !n.isStream) : []
            Entry {
                required property var modelData
                glyphName: modelData.isSink ? "󰕾" : "󰍬"
                text: modelData.description || modelData.name
                active: modelData === (modelData.isSink ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource)
                onClicked: {
                    if (modelData.isSink) Pipewire.preferredDefaultAudioSink = modelData;
                    else Pipewire.preferredDefaultAudioSource = modelData;
                }
            }
        }
        Entry { text: "Open mixer"; onClicked: Desktop.launch(["tui-popup", "wiremix"]) }
    }

    Column {
        visible: root.page === "media"; spacing: 8
        Section { visible: !Desktop.player; text: "No media players" }
        Repeater {
            model: parent.visible ? Mpris.players : null
            Column {
                required property var modelData
                id: player
                spacing: 6
                Entry {
                    text: player.modelData.trackTitle || player.modelData.identity
                    detail: player.modelData.trackArtist || player.modelData.identity
                    glyphName: "󰎈"; active: player.modelData.isPlaying
                    onClicked: player.modelData.togglePlaying()
                }
                Row {
                    spacing: 8
                    Tile { width: 64; glyphName: "󰒮"; Accessible.name: "Previous"; onClicked: player.modelData.previous() }
                    Tile { width: root.width - 144; text: player.modelData.isPlaying ? "Pause" : "Play"; onClicked: player.modelData.togglePlaying() }
                    Tile { width: 64; glyphName: "󰒭"; Accessible.name: "Next"; onClicked: player.modelData.next() }
                }
            }
        }
    }

    Column {
        visible: root.page === "windows"; spacing: 6
        Section { visible: !ToplevelManager.toplevels.values.length; text: "No open windows" }
        Repeater {
            model: parent.visible ? ToplevelManager.toplevels : null
            Entry {
                required property var modelData
                text: modelData.title || modelData.appId; detail: modelData.appId; active: modelData.activated
                onClicked: { modelData.activate(); Desktop.page = ""; }
            }
        }
    }

    Column {
        visible: root.page === "power"; spacing: 8
        Section {
            text: root.battery.isPresent ? "BATTERY  /  " + Math.round(root.battery.percentage * 100) + "%   " + UPowerDeviceState.toString(root.battery.state) : "AC POWER"
        }
        Repeater {
            model: parent.visible && root.battery.isPresent ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance] : []
            Entry {
                required property int modelData
                visible: modelData !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile
                text: ["Power saver", "Balanced", "Performance"][modelData]
                active: PowerProfiles.profile === modelData
                onClicked: PowerProfiles.profile = modelData
            }
        }
        Entry { glyphName: "󰐥"; text: "Power menu"; onClicked: Desktop.page = "session" }
    }

    Column {
        visible: root.page === "system"; spacing: 8
        Section { text: "PROCESSOR  /  " + (Number.isFinite(Desktop.cpuTemperature) ? Desktop.cpuTemperature + " °C" : "Temperature unavailable") }
        FileView {
            id: memory
            path: "/proc/meminfo"
            property string usage: ""
            onLoaded: {
                const total = Number(text().match(/MemTotal:\s+(\d+)/)?.[1]);
                const free = Number(text().match(/MemAvailable:\s+(\d+)/)?.[1]);
                usage = ((total - free) / 1048576).toFixed(1) + " / " + (total / 1048576).toFixed(1) + " GiB";
            }
        }
        Timer { interval: 3000; running: root.page === "system"; repeat: true; onTriggered: memory.reload() }
        Section { text: "MEMORY  /  " + memory.usage }
        Entry { text: "System monitor"; glyphName: ""; onClicked: Desktop.launch(["tui-popup", "btop"]) }
    }
}
