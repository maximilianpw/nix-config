import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    component Metric: QtObject {
        required property string title
        required property string unit
        property var history: []
        readonly property var latest: history[history.length - 1]
        readonly property real peak: unit === "%" || unit === "°" ? 100 : Math.max(1, ...history.map(p => p.value))

        function format(value) {
            if (!Number.isFinite(value)) return "—";
            if (unit === " KiB/s" && value >= 1024) return (value / 1024).toFixed(1) + " MiB/s";
            return Math.round(value) + unit;
        }
        function sample(value, detail = "") {
            if (!Number.isFinite(value)) return;
            const time = Date.now();
            history = [...history.filter(p => p.time > time - 60000 && p.time < time), { time, value, detail }];
        }
    }
    readonly property Metric processor: Metric { id: cpu; title: "Processor"; unit: "%" }
    readonly property Metric memoryUsage: Metric { id: ram; title: "Memory"; unit: "%" }
    readonly property Metric temperature: Metric { title: "Thermals"; unit: "°" }
    readonly property Metric networkUsage: Metric { id: net; title: "Network"; unit: " KiB/s" }
    readonly property list<QtObject> metrics: [cpu, ram, temperature, net]

    function refresh(celsius) {
        stat.reload(); memory.reload(); network.reload();
        temperature.sample(celsius);
    }

    FileView {
        path: "/proc/stat"; id: stat
        property real total: 0
        property real idle: 0
        onLoaded: {
            const fields = text().split("\n", 1)[0].split(/\s+/).slice(1, 9).map(Number);
            const sum = fields.reduce((a,b) => a+b, 0);
            const wait = fields[3] + fields[4];
            if (total && sum > total) {
                cpu.sample(Math.max(0, 100 * (1 - (wait - idle) / (sum - total))));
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
                net.sample(received + sent, "↓ " + net.format(received) + "   ↑ " + net.format(sent));
            }
            rx = down; tx = up; last = now;
        }
    }
}
