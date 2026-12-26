pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property bool dnd: TimeTools.dnd
    // A shell overlay can temporarily take focus from the fullscreen client.
    readonly property bool fullscreen: ToplevelManager.activeToplevel?.fullscreen ?? Hyprland.focusedWorkspace?.hasFullscreen ?? false
    property bool resizing: false
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "submap") root.resizing = event.data === "resize";
        }
    }

    function duration(seconds: real): string {
        const s = Math.max(0, Math.floor(seconds));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    property string elapsed: ""
    Timer {
        running: !!root.recording.status.started
        interval: 1000; repeat: true; triggeredOnStart: true
        onTriggered: root.elapsed = root.duration(Date.now() / 1000 - root.recording.status.started)
    }
    readonly property color base: "#0e0e10"
    readonly property color card: "#19191c"
    readonly property color hover: "#29292d"
    readonly property color track: "#36363b"
    readonly property color text: "#f1f1f4"
    readonly property color muted: "#a3a3ab"
    readonly property color accent: "#d3d6e0"
    readonly property color alert: "#ff9886"
    // Cubic control points measured from the corner; 0.45 would be circular.
    readonly property real cornerInset: 0.23
    readonly property int barHeight: 38
    // One more than Hyprland's gaps_out: fractional scaling otherwise leaves a line of wallpaper along window edges.
    readonly property int frame: 7
    readonly property string hostname: host.text().trim()
    FileView { id: host; path: "/proc/sys/kernel/hostname" }
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    property var panelScreen
    property string page: ""

    function panel(name: string, screen = focusedScreen) {
        if (page === name && panelScreen === screen) {
            page = "";
            return;
        }
        panelScreen = screen;
        page = name;
    }

    function launch(args) {
        page = "";
        Quickshell.execDetached(["systemd-run", "--user", "--scope", "--quiet", "--", ...args]);
    }

    property string osd: ""
    readonly property bool osdVisible: hideOsd.running
    function showOsd(kind: string) {
        if (kind === "brightness") brightnessRead.refresh();
        osd = kind;
        hideOsd.restart();
    }
    Timer { id: hideOsd; interval: 1100 }

    property int brightness: -1
    function setBrightness(percent: int) {
        brightness = percent;
        commitBrightness.restart();
    }
    Timer {
        id: commitBrightness
        interval: 60
        onTriggered: {
            if (brightnessWrite.running) restart();
            else brightnessWrite.running = true;
        }
    }
    Process {
        id: brightnessWrite
        command: ["brightnessctl", "-c", "backlight", "set", root.brightness + "%"]
        onExited: brightnessRead.refresh()
    }
    Process {
        id: brightnessRead
        command: ["brightnessctl", "-c", "backlight", "-m"]
        function refresh() { running = true; }
        running: true
        stdout: SplitParser {
            onRead: line => {
                const percent = parseInt(line.split(",")[3], 10);
                if (Number.isFinite(percent) && !commitBrightness.running && !brightnessWrite.running) root.brightness = percent;
            }
        }
    }
    onPageChanged: if (page === "controls" || page === "power") brightnessRead.refresh()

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
    // Keep a minute of history across panel openings on the existing sensor tick.
    readonly property SystemStats stats: SystemStats {}
    Timer {
        interval: root.page === "system" ? 1000 : 3000
        repeat: true; running: true
        onTriggered: {
            if (sensor.path) sensor.reload();
            root.stats.refresh(root.cpuTemperature);
        }
    }

    readonly property var audio: Pipewire.defaultAudioSink?.audio
    readonly property var mic: Pipewire.defaultAudioSource?.audio
    // DankMaterialShell Services/AudioService.qml (LICENSE.DankMaterialShell).
    // Step from the requested value, not an earlier PipeWire echo during fast scrolls.
    property var sinkVolumeWrites: []
    property bool writingSinkVolume: false
    onAudioChanged: sinkVolumeWrites = []
    function stepVolume(steps) {
        if (!audio) return;
        const pending = sinkVolumeWrites;
        const current = pending.length ? pending[pending.length - 1] : Math.round(audio.volume * 100);
        const next = Math.max(0, Math.min(100, current + steps * 5));
        if (next !== current) {
            writingSinkVolume = true;
            audio.volume = next / 100;
            writingSinkVolume = false;
            sinkVolumeWrites = pending.concat([next]).slice(-8);
        }
        showOsd("volume");
    }
    function handleSinkVolumeEcho() {
        if (writingSinkVolume || !sinkVolumeWrites.length) return;
        const idx = sinkVolumeWrites.indexOf(Math.round(audio.volume * 100));
        sinkVolumeWrites = idx < 0 ? [] : sinkVolumeWrites.slice(idx + 1);
    }

    // DankMaterialShell Modules/OSD/{Volume,MicVolume}OSD.qml. Ignore initial
    // device discovery, mixer edits and apps continuously adjusting mic gain.
    Timer { id: settling; interval: 600; running: true }
    function externalOsd(kind) {
        if (!settling.running && page !== "controls" && page !== "audio") showOsd(kind);
    }
    Connections {
        target: root.audio ?? null
        function onVolumesChanged() {
            root.handleSinkVolumeEcho();
            root.externalOsd("volume");
        }
        function onMutedChanged() { root.externalOsd("volume"); }
    }
    Connections {
        target: root.mic ?? null
        function onMutedChanged() { root.externalOsd("microphone"); }
    }
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0]
    // The visualizer monitors output, not the microphone.
    readonly property bool capturing: Pipewire.linkGroups.values.some(link => link.state === PwLinkState.Active
        && link.target?.isStream && !link.source?.isStream
        && !(link.source?.isSink && link.target.name === "cava"))

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource, ...Pipewire.linkGroups.values].filter(Boolean)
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
