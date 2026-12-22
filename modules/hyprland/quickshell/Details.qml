import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Column {
    id: root
    spacing: 8
    required property string page
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var battery: UPower.displayDevice

    component Entry: Tile { width: root.width }
    component Section: Caption { width: root.width; mono: true; height: 24 }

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
        Loader {
            active: parent.visible; visible: !!item?.streams.length; width: root.width
            sourceComponent: StreamMixer {}
        }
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
        Entry { text: "Open Wiremix"; onClicked: Desktop.launch(["tui-popup", "wiremix"]) }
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
        Repeater {
            model: parent.visible ? UPower.devices.values.filter(d => d.isLaptopBattery && d.isPresent) : []
            Column {
                required property var modelData
                width: root.width
                readonly property int remaining: modelData.timeToFull || modelData.timeToEmpty
                Section { text: (modelData.model || "Battery") + "   ·   " + Math.abs(modelData.changeRate).toFixed(1) + " W" }
                Section {
                    visible: parent.remaining > 0
                    text: Math.floor(parent.remaining / 3600) + "h " + Math.floor(parent.remaining / 60 % 60) + "m to " + (modelData.timeToFull ? "full" : "empty")
                }
                Section { visible: modelData.healthSupported; text: "HEALTH   " + Math.round(modelData.healthPercentage) + "%   ·   " + modelData.energyCapacity.toFixed(1) + " Wh" }
            }
        }
        Repeater {
            model: parent.visible ? root.adapter?.devices.values.filter(d => d.connected && d.batteryAvailable) ?? [] : []
            Section { required property var modelData; text: modelData.name + "   ·   " + Math.round(modelData.battery * 100) + "%" }
        }
        Entry { glyphName: "󰐥"; text: "Power menu"; onClicked: Desktop.page = "session" }
    }
}
