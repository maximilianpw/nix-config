import QtQuick
import QtQuick.Controls

Column {
    id: page
    spacing: 12
    function shortcut(key) {
        if (custom.activeFocus) return false;
        switch (key) {
        case Qt.Key_Space: if (start.enabled) TimeTools.toggle(); break;
        case Qt.Key_L: TimeTools.lap(); break;
        case Qt.Key_R: TimeTools.reset(); break;
        default: return false;
        }
        return true;
    }
    Row {
        spacing: 6
        Repeater {
            model: ["Timer", "Stopwatch"]
            Tile {
                required property int index
                required property string modelData
                width: (page.width - 6) / 2; compact: true; text: modelData
                active: TimeTools.stopwatch === (index === 1)
                enabled: !TimeTools.active || active
                onClicked: { TimeTools.stopwatch = index === 1; page.forceActiveFocus(); }
            }
        }
    }
    Item {
        width: parent.width; height: 184
        TimeRing { anchors.centerIn: parent; width: 176; height: 176; thickness: 6 }
        Column {
            anchors.centerIn: parent
            Caption {
                anchors.horizontalCenter: parent.horizontalCenter; mono: true; color: Desktop.text
                font.pixelSize: text.length > 8 ? 18 : text.length > 6 ? 24 : 32
                text: TimeTools.stopwatch ? TimeTools.format(TimeTools.elapsed) : TimeTools.display
            }
            Caption {
                anchors.horizontalCenter: parent.horizontalCenter; color: Desktop.muted
                text: TimeTools.finished ? "Finished" : TimeTools.running ? (TimeTools.stopwatch ? "Elapsed" : "Remaining") : TimeTools.active ? "Paused" : "Ready"
            }
        }
    }
    Row {
        visible: !TimeTools.stopwatch; enabled: !TimeTools.active; spacing: 6
        Repeater {
            model: [5, 15, 25, 50]
            Tile {
                required property int modelData
                width: (page.width - 100) / 4; compact: true; text: modelData + "m"
                active: modelData === TimeTools.minutes
                onClicked: { custom.clear(); TimeTools.minutes = modelData; }
            }
        }
        TextField {
            id: custom
            width: 76; height: 34; horizontalAlignment: TextInput.AlignHCenter
            placeholderText: "Min"; placeholderTextColor: Desktop.muted; color: Desktop.text
            font.family: "IBM Plex Sans"; font.pixelSize: 14; selectByMouse: true
            Accessible.name: "Custom minutes"
            validator: IntValidator { bottom: 1; top: 999 }
            maximumLength: 3
            background: Squircle { radius: 16; outline: custom.activeFocus ? Desktop.accent : "transparent" }
            onTextEdited: if (acceptableInput) TimeTools.minutes = Number(text)
            onAccepted: if (acceptableInput) TimeTools.toggle()
            Component.onCompleted: if (![5, 15, 25, 50].includes(TimeTools.minutes)) text = String(TimeTools.minutes)
        }
    }
    Tile {
        width: parent.width; compact: true; visible: !TimeTools.stopwatch
        glyphName: TimeTools.quietFocus ? "󰂛" : "󰂚"; text: "Silence notifications during timer"
        active: TimeTools.quietFocus; onClicked: TimeTools.quietFocus = !active
    }
    Row {
        spacing: 8
        Tile {
            id: start
            width: page.width - (TimeTools.stopwatch ? 220 : 110); active: true
            text: TimeTools.running ? "Pause" : TimeTools.finished ? "Restart" : TimeTools.active ? "Resume" : "Start"
            enabled: TimeTools.active || TimeTools.stopwatch || !custom.text || custom.acceptableInput
            onClicked: TimeTools.toggle()
        }
        Tile { width: 102; text: "Lap"; visible: TimeTools.stopwatch; enabled: TimeTools.running; onClicked: TimeTools.lap() }
        Tile { width: 102; text: "Reset"; enabled: TimeTools.active; onClicked: TimeTools.reset() }
    }
    Repeater {
        model: TimeTools.laps
        Row {
            required property int index
            required property real modelData
            width: page.width
            Caption { width: parent.width / 2; text: "Lap " + (TimeTools.laps.length - parent.index); color: Desktop.muted }
            Caption { width: parent.width / 2; horizontalAlignment: Text.AlignRight; mono: true; color: Desktop.text; text: TimeTools.format(parent.modelData) }
        }
    }
}
