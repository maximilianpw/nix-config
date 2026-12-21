import QtQuick
import Quickshell.Io

Column {
    id: root
    spacing: 8
    component Query: Process {
        id: query
        property var result: null
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try { query.result = text.trim() ? JSON.parse(text) : null; }
                catch (error) { query.result = null; }
            }
        }
        onExited: code => { if (code !== 0) result = null; }
    }
    Query { id: fleet; command: ["fleet", "list", "--json"] }
    Query { id: sessions; command: ["rex", "--autostart=false", "ls", "--json"] }
    Query { id: agents; command: ["fleet", "agents", "--local", "--json"] }
    Process {
        id: presence
        property var online: null
        command: ["fleet", "pick", "--all", "--where", "online"]; running: true
        stdout: StdioCollector { onStreamFinished: presence.online = text.trim().split("\n") }
        onExited: code => { if (code !== 0) online = null; }
    }
    Timer {
        running: true; repeat: true; interval: 5000
        onTriggered: { presence.running = true; sessions.running = true; agents.running = true; }
    }
    component Heading: Caption { width: root.width; mono: true; height: 24 }
    Heading { text: fleet.result ? "HOSTS   /   OPEN SHELL" : "FLEET UNAVAILABLE" }
    Grid {
        columns: 2; spacing: 8
        Repeater {
            model: fleet.result?.hosts ?? []
            Tile {
                required property var modelData
                width: (root.width - 8) / 2
                glyphName: "󰆍"; text: modelData.name
                active: modelData.current || !!presence.online?.includes(text)
                detail: modelData.current ? "Local" : !presence.online ? "Unknown" : active ? "Online" : "Offline"
                onClicked: Desktop.launch(modelData.current ? ["ghostty"] : ["ghostty", "-e", "fleet", "shell", modelData.name])
            }
        }
    }
    Heading { text: "LOCAL AGENTS" }
    Repeater {
        id: reports
        model: agents.result?.filter(a => a.state !== "gone") ?? []
        Caption {
            required property var modelData
            width: root.width
            text: modelData.agent + "   ·   " + modelData.state + (modelData.cwd ? "   /   " + modelData.cwd.split("/").pop() : "")
            color: modelData.state === "needs-input" ? Desktop.alert : Desktop.accent
        }
    }
    Caption { visible: !reports.count; text: agents.result ? "No reported activity" : "Agent status unavailable" }
    Heading { text: "REX   /   LOCAL SESSIONS" }
    Repeater {
        model: sessions.result?.sessions ?? []
        Tile {
            required property var modelData
            width: root.width; compact: true; glyphName: "󰘔"
            text: modelData.label || modelData.session_id
            onClicked: Desktop.launch(["rex-rune", "rex://session?host=local&session=" + encodeURIComponent(modelData.session_id)])
        }
    }
    Caption { visible: !sessions.result?.sessions?.length; text: "No local sessions available" }
}
