pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

Singleton {
    id: root

    enum Layout { Islands, Flush, Focus }
    property int layout: Desktop.Flush

    function cycleLayout() {
        layout = layout === Desktop.Islands ? Desktop.Flush
               : layout === Desktop.Flush ? Desktop.Focus : Desktop.Islands;
    }

    property var palette: ({})
    readonly property color base: palette.base ?? "#14171e"
    readonly property color text: palette.text ?? "#e2e8ed"
    readonly property color muted: palette.muted ?? "#b3becd"
    readonly property color accent: palette.accent ?? "#accbff"
    readonly property color ink: palette.ink ?? "#102038"
    readonly property color alert: palette.alert ?? "#ffb4a9"

    FileView {
        path: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/noctalia/bar-colors.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.palette = JSON.parse(text())
    }

    function message(...args) {
        Quickshell.execDetached(["noctalia", "msg", ...args]);
    }

    function panel(tab: string) {
        message("panel-toggle", "control-center", tab);
    }

    // hwmon numbers change across boots. Discover the package sensor once,
    // then read it directly without spawning a process on every tick.
    Process {
        command: ["sh", "-c", "grep -lxE 'Package id 0|Tctl' /sys/class/hwmon/hwmon*/temp*_label"]
        running: true
        stdout: SplitParser {
            onRead: path => {
                if (!sensor.path) sensor.path = path.replace(/_label$/, "_input");
            }
        }
    }

    readonly property real cpuTemperature: sensor.celsius
    FileView {
        id: sensor
        property real celsius: NaN
        printErrors: false
        onLoaded: celsius = Math.round(parseInt(text(), 10) / 1000)
        onLoadFailed: celsius = NaN
    }
    Timer {
        interval: 3000
        repeat: true
        running: sensor.path !== ""
        onTriggered: sensor.reload()
    }

    readonly property var audio: Pipewire.defaultAudioSink?.audio
    readonly property var player: Mpris.players.values.find(p => p.isPlaying)
    readonly property bool capturing: Pipewire.linkGroups.values.some(link => link.state === PwLinkState.Active && link.target?.isStream && !link.source?.isStream)

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, ...Pipewire.linkGroups.values].filter(Boolean)
    }

    // Run each probe once for the session, not once per connected screen.
    component Probe: Process {
        id: probe
        property var status: ({})
        property bool pending: false

        function refresh() {
            if (running) pending = true;
            else running = true;
        }

        Component.onCompleted: refresh()
        stdout: StdioCollector {
            onStreamFinished: if (text.trim()) probe.status = JSON.parse(text)
        }
        onExited: {
            if (pending) {
                pending = false;
                Qt.callLater(refresh);
            }
        }
    }

    readonly property Probe recording: Probe { command: ["screen-record", "status"] }
    readonly property Probe idle: Probe { command: ["desktop-toggle", "idle", "status"] }
    readonly property Probe nightlight: Probe { command: ["desktop-toggle", "nightlight", "status"] }
    readonly property Probe tailscale: Probe { command: ["desktop-tailscale", "status"] }

    function refresh(feature: string) {
        switch (feature) {
        case "recording": recording.refresh(); break;
        case "idle": idle.refresh(); break;
        case "nightlight": nightlight.refresh(); break;
        case "tailscale": tailscale.refresh(); break;
        }
    }

    // IPC handles clicks and hotkeys. Reconcile scheduled and external changes.
    Timer {
        interval: 30000
        repeat: true
        running: true
        onTriggered: {
            root.idle.refresh();
            root.nightlight.refresh();
            root.tailscale.refresh();
            root.recording.refresh();
        }
    }
}
