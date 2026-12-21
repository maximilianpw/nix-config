import QtQuick
import Quickshell.Io

Column {
    id: root
    spacing: 10
    component Graph: Rectangle {
        id: graph
        required property string title
        property string value: "—"
        property var history: []
        property real maximum: 100
        width: root.width; height: 72; radius: 12; color: Desktop.card
        function sample(amount, label) {
            if (!Number.isFinite(amount)) return;
            value = label;
            history = [...history.slice(-59), amount];
            chart.requestPaint();
        }
        Caption { x: 12; y: 8; text: graph.title }
        Caption { anchors.right: parent.right; anchors.rightMargin: 12; y: 10; mono: true; color: Desktop.accent; text: graph.value }
        Canvas {
            id: chart
            x: 12; y: 34; width: parent.width - 24; height: 30
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = Desktop.accent;
                const data = graph.history;
                const peak = Math.max(graph.maximum, ...data);
                for (let i = 0; i < data.length; i++) {
                    const h = Math.max(2, height * data[i] / peak);
                    ctx.fillRect((60 - data.length + i) * width / 60, height - h, width / 60 - 2, h);
                }
            }
        }
    }
    Graph { id: cpu; title: "Processor" }
    Graph { id: temp; title: "Temperature"; visible: Number.isFinite(Desktop.cpuTemperature) }
    Graph { id: ram; title: "Memory" }
    Graph { id: net; title: "Network"; maximum: 1 }
    FileView {
        path: "/proc/stat"; id: stat
        property real total: 0
        property real idle: 0
        onLoaded: {
            const fields = text().split("\n", 1)[0].split(/\s+/).slice(1, 9).map(Number);
            const sum = fields.reduce((a,b) => a+b, 0);
            const wait = fields[3] + fields[4];
            if (total && sum > total) {
                const load = Math.round(100 * (1 - (wait - idle) / (sum - total)));
                cpu.sample(load, load + "%");
            }
            total = sum; idle = wait;
        }
    }
    FileView {
        path: "/proc/meminfo"; id: memory
        onLoaded: {
            const total = Number(text().match(/MemTotal:\s+(\d+)/)?.[1]);
            const used = total - Number(text().match(/MemAvailable:\s+(\d+)/)?.[1]);
            ram.sample(100 * used / total, (used / 1048576).toFixed(1) + " / " + (total / 1048576).toFixed(1) + " GiB");
        }
    }
    FileView {
        path: "/proc/net/dev"; id: network
        property real last: 0
        property real rx: 0
        property real tx: 0
        onLoaded: {
            let down = 0, up = 0;
            for (const row of text().trim().split("\n")) {
                const [name, data] = row.split(":");
                if (!data || !/^(en|eth|wl|ww)/.test(name.trim())) continue;
                const fields = data.trim().split(/\s+/);
                down += Number(fields[0]); up += Number(fields[8]);
            }
            const now = Date.now();
            if (last && now > last) {
                const rate = bytes => Math.max(0, Math.round(bytes * 1000 / (now - last) / 1024));
                const received = rate(down - rx), sent = rate(up - tx);
                net.sample(received + sent, "↓ " + received + "   ↑ " + sent + " KiB/s");
            }
            rx = down; tx = up; last = now;
        }
    }
    Timer {
        interval: 1000; repeat: true; running: true
        onTriggered: {
            stat.reload(); memory.reload(); network.reload();
            temp.sample(Desktop.cpuTemperature, Desktop.cpuTemperature + " °C");
        }
    }
    Caption { id: disk; mono: true; width: root.width }
    Process {
        command: ["df", "-h", "--output=used,size,pcent", "/"]; running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const fields = text.trim().split("\n").pop().trim().split(/\s+/);
                if (fields.length === 3) disk.text = "ROOT   " + fields[0] + " / " + fields[1] + "   ·   " + fields[2];
            }
        }
    }
    Caption { mono: true; text: "TOP PROCESSES   /   RESIDENT MEMORY" }
    Process {
        id: processes
        command: ["ps", "-eo", "rss=,comm=", "--sort=-rss"]; running: true
        stdout: StdioCollector {
            onStreamFinished: tasks.model = text.trim().split("\n").slice(0, 4).filter(Boolean)
        }
    }
    Timer { interval: 4000; running: true; repeat: true; onTriggered: processes.running = true }
    Repeater {
        id: tasks
        Caption {
            required property string modelData
            width: root.width; mono: true; color: Desktop.text
            text: Math.round(parseInt(modelData) / 1024) + " MiB   " + modelData.trim().replace(/^\d+\s+/, "")
        }
    }
    Tile { width: root.width; text: "System monitor"; glyphName: ""; onClicked: Desktop.launch(["tui-popup", "btop"]) }
}
