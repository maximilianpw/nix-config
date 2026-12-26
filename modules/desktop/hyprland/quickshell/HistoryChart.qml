import QtQuick

Squircle {
    id: graph
    required property var metric
    readonly property var samples: metric.history
    readonly property var latest: metric.latest
    readonly property int span: samples.length > 1 ? latest.time - samples[0].time : 0
    property int cursor: -1
    readonly property int index: {
        if (pointer.hovered && span > 0) {
            const time = samples[0].time + span * pointer.point.position.x / plot.width;
            // Sampling speeds up when the panel opens, so match by time, not array index.
            for (let i = 1; i < samples.length; i++)
                if (time < (samples[i - 1].time + samples[i].time) / 2) return i - 1;
        }
        return cursor < 0 ? samples.length - 1 : Math.min(cursor, samples.length - 1);
    }
    readonly property var sample: samples[index]
    readonly property string detail: !sample ? "Collecting…" : sample !== latest
        ? Math.round((latest.time - sample.time) / 1000) + "s ago" : sample.detail || "Now"
    implicitHeight: 208
    activeFocusOnTab: true
    outline: activeFocus ? Desktop.accent : "transparent"
    Accessible.name: metric.title + " history · " + reading.text + " · " + detail
    Keys.onLeftPressed: cursor = Math.max(0, index - 1)
    Keys.onRightPressed: cursor = index + 1 >= samples.length - 1 ? -1 : index + 1
    onActiveFocusChanged: if (!activeFocus) cursor = -1
    onMetricChanged: cursor = -1

    Caption { x: 18; y: 14; text: graph.metric.title; color: Desktop.accent }
    Caption {
        id: reading
        x: 17; y: 33; height: 48; width: parent.width - 34
        font.pixelSize: graph.metric.unit === " KiB/s" ? 30 : 40
        text: graph.metric.format(graph.sample?.value)
    }
    Squircle {
        anchors.right: parent.right; anchors.rightMargin: 16; y: 13
        width: Math.min(graph.width - 135, badge.implicitWidth + 20); height: 28; radius: 14
        color: Desktop.base
        Caption {
            id: badge; anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
            horizontalAlignment: Text.AlignHCenter
            text: graph.detail; font.pixelSize: 12; color: Desktop.muted
        }
    }
    Item {
        id: plot
        x: 20; y: 86; width: parent.width - 40; height: 86
        function px(p) { return graph.span > 0 ? width * (p.time - graph.samples[0].time) / graph.span : width; }
        function py(p) { return 4 + (height - 8) * (1 - Math.min(1, p.value / graph.metric.peak)); }
        HoverHandler {
            id: pointer
            cursorShape: Qt.CrossCursor
            onHoveredChanged: graph.cursor = -1
        }
        Canvas {
            id: curve
            anchors.fill: parent
            Connections { target: graph; function onSamplesChanged() { curve.requestPaint(); } }
            onPaint: {
                const ctx = getContext("2d"), data = graph.samples;
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = Desktop.hover;
                for (let i = 1; i <= 3; i++) ctx.fillRect(0, i * height / 3 - 1, width, 1);
                if (data.length < 2) return;
                ctx.beginPath();
                ctx.moveTo(0, plot.py(data[0]));
                for (let i = 1; i < data.length; i++) {
                    const x = plot.px(data[i]), y = plot.py(data[i]);
                    const mid = (plot.px(data[i-1]) + x) / 2;
                    ctx.bezierCurveTo(mid, plot.py(data[i-1]), mid, y, x, y);
                }
                ctx.strokeStyle = Desktop.accent; ctx.lineWidth = 2.5; ctx.stroke();
                ctx.lineTo(width, height); ctx.lineTo(0, height); ctx.closePath();
                const fade = ctx.createLinearGradient(0, 0, 0, height);
                fade.addColorStop(0, Qt.alpha(Desktop.accent, 0.35));
                fade.addColorStop(1, "transparent");
                ctx.fillStyle = fade; ctx.fill();
            }
        }
        Item {
            visible: !!graph.sample
            x: graph.sample ? plot.px(graph.sample) : 0
            Rectangle {
                visible: pointer.hovered || graph.cursor >= 0
                width: 1; height: plot.height; color: Desktop.muted
            }
            Rectangle {
                x: -5; y: graph.sample ? plot.py(graph.sample) - 5 : 0
                width: 10; height: 10; radius: 5; color: Desktop.accent
            }
        }
    }
    Caption { x: 18; y: 178; text: graph.span ? Math.round(graph.span / 1000) + "s ago" : ""; font.pixelSize: 12; color: Desktop.muted }
    Caption { anchors.right: parent.right; anchors.rightMargin: 18; y: 178; text: "Now"; font.pixelSize: 12; color: Desktop.muted }
}
