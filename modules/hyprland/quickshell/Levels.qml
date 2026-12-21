import QtQuick

Column {
    property bool input: false
    property bool backlight: true
    spacing: 6
    Level {
        width: parent.width; visible: !!Desktop.audio
        icon: muted ? "󰝟" : "󰕾"; label: "Volume"
        percent: (Desktop.audio?.volume ?? 0) * 100
        muted: Desktop.audio?.muted ?? false
        onToggle: Desktop.audio.muted = !muted
        onAdjusted: value => Desktop.audio.volume = value / 100
    }
    Level {
        width: parent.width; visible: parent.input && !!Desktop.mic
        icon: muted ? "󰍭" : "󰍬"; label: "Microphone"
        percent: (Desktop.mic?.volume ?? 0) * 100
        muted: Desktop.mic?.muted ?? false
        onToggle: Desktop.mic.muted = !muted
        onAdjusted: value => Desktop.mic.volume = value / 100
    }
    Level {
        width: parent.width; visible: parent.backlight && Desktop.brightness >= 0
        icon: "󰃠"; label: "Brightness"; minimum: 1
        percent: Desktop.brightness
        onToggle: Desktop.setBrightness(50)
        onAdjusted: value => Desktop.setBrightness(value)
    }
}
