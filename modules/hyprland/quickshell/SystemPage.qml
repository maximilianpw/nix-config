import QtQuick
import Quickshell.Io

Column {
    id: root
    spacing: 9
    readonly property var stats: Desktop.stats
    property var selected: stats.processor

    HistoryChart { width: root.width; metric: root.selected }
    Row {
        width: root.width; spacing: 8
        Repeater {
            model: root.stats.metrics.filter(m => m !== root.selected && (m !== root.stats.temperature || Number.isFinite(Desktop.cpuTemperature)))
            id: gauges
            Tile {
                id: gauge
                required property var modelData
                readonly property real fraction: Math.min(1, (modelData.latest?.value ?? 0) / modelData.peak)
                readonly property string value: modelData.format(modelData.latest?.value)
                width: (root.width + 8) / Math.max(1, gauges.count) - 8; height: 110
                Accessible.name: modelData.title + " · " + value
                onClicked: {
                    const metric = modelData;
                    root.selected = metric;
                }
                contentItem: Item {
                    Canvas {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 9; width: 76; height: 68
                        id: dial
                        Connections { target: gauge; function onFractionChanged() { dial.requestPaint(); } }
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            ctx.lineWidth = 6; ctx.lineCap = "round";
                            const start = Math.PI * 0.77, sweep = Math.PI * 1.46;
                            ctx.beginPath(); ctx.arc(38, 37, 30, start, start + sweep);
                            ctx.strokeStyle = Desktop.track; ctx.stroke();
                            ctx.beginPath(); ctx.arc(38, 37, 30, start, start + sweep * gauge.fraction);
                            ctx.strokeStyle = Desktop.accent; ctx.stroke();
                        }
                    }
                    Caption {
                        width: parent.width; y: 34; height: 24; horizontalAlignment: Text.AlignHCenter
                        text: gauge.value; font.pixelSize: text.length > 6 ? 10 : 15; font.weight: Font.DemiBold
                    }
                    Caption {
                        width: parent.width; y: 77; horizontalAlignment: Text.AlignHCenter
                        text: gauge.modelData.title; font.pixelSize: 13
                    }
                }
            }
        }
    }
    Squircle {
        id: disk
        width: root.width; height: 66
        property real fraction: 0
        property string usage: "—"
        Caption { x: 16; y: 12; text: "Storage" }
        Caption {
            anchors.right: parent.right; anchors.rightMargin: 16; y: 13
            text: disk.usage; font.pixelSize: 13; color: Desktop.muted
        }
        Rectangle {
            x: 16; y: 43; width: parent.width - 32; height: 6; radius: 3; color: Desktop.track
            Rectangle { width: parent.width * disk.fraction; height: parent.height; radius: 3; color: Desktop.accent }
        }
        Process {
            command: ["df", "-h", "--output=used,size,pcent", "/"]; running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    const fields = text.trim().split("\n").pop().trim().split(/\s+/);
                    if (fields.length !== 3 || !Number.isFinite(parseInt(fields[2]))) return;
                    disk.usage = fields[0] + " of " + fields[1] + "  ·  " + fields[2];
                    disk.fraction = Math.min(1, parseInt(fields[2]) / 100);
                }
            }
        }
    }
    Row {
        spacing: 8
        Tile {
            id: expand
            width: (root.width - 8) / 2; compact: true
            text: "Top processes"; glyphName: active ? "󰅃" : "󰅀"
            onClicked: active = !active
        }
        Tile {
            width: (root.width - 8) / 2; compact: true
            text: "System monitor"; glyphName: ""; onClicked: Desktop.launch(["tui-popup", "btop"])
        }
    }
    Process {
        id: processes
        command: ["ps", "-eo", "rss=,comm=", "--sort=-rss"]
        stdout: StdioCollector {
            onStreamFinished: tasks.model = text.trim().split("\n").slice(0, 4).filter(Boolean)
        }
    }
    Timer { interval: 4000; running: expand.active; triggeredOnStart: true; repeat: true; onTriggered: processes.running = true }
    Repeater {
        id: tasks
        Caption {
            required property string modelData
            visible: expand.active; width: root.width; leftPadding: 14
            text: Math.round(parseInt(modelData) / 1024) + " MiB   " + modelData.trim().replace(/^\d+\s+/, "")
        }
    }
}
