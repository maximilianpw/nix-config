pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: agents
    property var reports: null
    readonly property int waiting: reports?.filter(a => a.state === "needs-input").length ?? 0
    readonly property int working: reports?.filter(a => a.state === "running").length ?? 0
    function refresh() { query.running = true; }
    Process {
        id: query
        command: ["fleet", "agents", "--local", "--json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                // Never pass task, transcript or prompt text through to the UI.
                try {
                    agents.reports = JSON.parse(text).filter(a => a.state !== "gone").map(a => ({
                        name: a.agent, state: a.state, project: a.cwd?.split("/").pop(), session: a.session_id
                    })).sort((a, b) => Number(b.state === "needs-input") - Number(a.state === "needs-input"));
                } catch (error) { agents.reports = null; }
            }
        }
        onExited: code => { if (code !== 0) agents.reports = null; }
    }
    Timer {
        interval: agents.working || agents.waiting ? 4000 : 12000
        running: true; repeat: true; onTriggered: agents.refresh()
    }
}
