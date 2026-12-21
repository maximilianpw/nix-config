pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

Singleton {
    id: root

    enum Layout { Islands, Flush, Focus }
    property alias layout: preferences.layout
    property alias dnd: preferences.dnd
    property alias motion: preferences.motion
    property alias cool: preferences.cool
    FileView {
        id: settings
        path: Quickshell.statePath("desktop.json")
        printErrors: false
        adapter: JsonAdapter {
            id: preferences
            property int layout: Desktop.Flush
            property bool dnd: false
            property bool motion: true
            property bool cool: false
            onAdapterUpdated: settings.writeAdapter()
        }
    }

    function cycleLayout() {
        layout = (layout + 1) % 3;
    }

    // Road asphalt, glacier sky, oxidised paint and the aircraft's wing stripe.
    readonly property color base: "#151a23"
    readonly property color card: "#242b36"
    readonly property color text: "#edf1f4"
    readonly property color muted: "#aebccc"
    readonly property color accent: cool ? "#adcdf3" : "#b3d4c3"
    readonly property color ink: "#17262a"
    readonly property color alert: "#ff9886"
    readonly property color stripe: "#ea6655"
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
    function showOsd(kind: string) {
        if (kind === "brightness") brightnessRead.refresh();
        osd = kind;
        hideOsd.restart();
    }
    Timer { id: hideOsd; interval: 1100; onTriggered: root.osd = "" }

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
    Timer {
        interval: 3000
        repeat: true
        running: sensor.path !== ""
        onTriggered: sensor.reload()
    }

    readonly property var audio: Pipewire.defaultAudioSink?.audio
    readonly property var mic: Pipewire.defaultAudioSource?.audio
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0]
    readonly property bool capturing: Pipewire.linkGroups.values.some(link => link.state === PwLinkState.Active && link.target?.isStream && !link.source?.isStream)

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
