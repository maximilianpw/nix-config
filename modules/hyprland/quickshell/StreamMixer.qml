import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Column {
    id: mixer
    spacing: 6
    readonly property var links: Pipewire.linkGroups.values.filter(link => link.state === PwLinkState.Active
        && link.source?.isStream && link.source.audio && link.target?.isSink && !link.target.isStream)
    readonly property var outputs: Pipewire.nodes.values.filter(node => node.audio && node.isSink && !node.isStream)
    readonly property var streams: [...new Set(links.map(link => link.source))]
    PwObjectTracker { objects: [...mixer.streams, ...mixer.outputs] }
    Caption { text: "APPLICATIONS"; mono: true; height: 24 }
    Repeater {
        model: ScriptModel { values: mixer.streams; comparisonMode: ObjectComparison.Identity }
        Column {
            id: row
            required property var modelData
            readonly property var device: mixer.links.find(link => link.source === modelData)?.target
            readonly property string name: modelData.properties["application.name"] || modelData.description || modelData.name
            property bool choosing: false
            width: mixer.width; spacing: 3
            Row {
                width: parent.width; spacing: 8
                Caption { width: parent.width - route.width - 8; height: 30; text: row.name }
                Tile {
                    id: route
                    compact: true; height: 30; width: Math.min(implicitWidth, parent.width * 0.56)
                    text: (row.device?.description || row.device?.name || "Output") + (mixer.outputs.length > 1 ? "  ▾" : "")
                    Accessible.name: "Output for " + row.name
                    active: row.choosing; enabled: mixer.outputs.length > 1
                    onClicked: row.choosing = !row.choosing
                }
            }
            Level {
                width: parent.width; label: row.name; icon: muted ? "󰝟" : "󰕾"
                muted: row.modelData.audio.muted; percent: row.modelData.audio.volume * 100
                onToggle: row.modelData.audio.muted = !muted
                onAdjusted: value => row.modelData.audio.volume = value / 100
            }
            Repeater {
                model: row.choosing ? mixer.outputs : []
                Tile {
                    required property var modelData
                    compact: true; width: row.width; text: modelData.description || modelData.name
                    active: row.device === modelData; enabled: !!modelData.properties["object.serial"]
                    onClicked: {
                        // WirePlumber target.object takes an object serial, not the reusable node id.
                        Quickshell.execDetached(["pw-metadata", String(row.modelData.id), "target.object", String(modelData.properties["object.serial"]), "Spa:Id"]);
                        row.choosing = false;
                    }
                }
            }
        }
    }
}
