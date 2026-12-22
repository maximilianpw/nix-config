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
    Component.onCompleted: LocalAgents.refresh()
    function openSession(id) {
        Desktop.launch(["rex-rune", "rex://session?host=local&session=" + encodeURIComponent(id)]);
    }
    Process {
        id: presence
        property var online: null
        command: ["fleet", "pick", "--all", "--where", "online"]; running: true
        stdout: StdioCollector { onStreamFinished: presence.online = text.trim().split("\n") }
        onExited: code => { if (code !== 0) online = null; }
    }
    Timer {
        running: true; repeat: true; interval: 5000
        onTriggered: { presence.running = true; sessions.running = true; }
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
        model: LocalAgents.reports ?? []
        Tile {
            required property var modelData
            // An agent session is not necessarily a Rex session. Never infer one from a cwd.
            readonly property bool linked: !!modelData.session && !!sessions.result?.sessions?.some(s => s.session_id === modelData.session)
            width: root.width
            text: modelData.name + (modelData.project ? "  ·  " + modelData.project : "")
            detail: (modelData.state === "needs-input" ? "Needs input" : modelData.state) + (linked ? "   ·   Open Rex session" : "")
            danger: modelData.state === "needs-input"
            glyphName: linked ? "󰘔" : "󰚩"; enabled: linked; opacity: 1
            onClicked: if (linked) root.openSession(modelData.session)
        }
    }
    Caption { visible: !reports.count; text: LocalAgents.reports ? "No reported activity" : "Agent status unavailable" }
    Heading { text: "REX   /   LOCAL SESSIONS" }
    Repeater {
        model: sessions.result?.sessions ?? []
        Tile {
            required property var modelData
            width: root.width; compact: true; glyphName: "󰘔"
            text: modelData.label || modelData.session_id
            onClicked: root.openSession(modelData.session_id)
        }
    }
    Caption { visible: !sessions.result?.sessions?.length; text: "No local sessions available" }
}
