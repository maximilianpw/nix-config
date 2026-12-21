import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Column {
    id: root
    spacing: 12
    property var bins: []
    Process {
        command: ["cava", "-p", Quickshell.shellPath("cava.conf")]
        running: !!Desktop.player?.isPlaying
        stdout: SplitParser {
            onRead: line => root.bins = line.split(";").map(Number)
        }
    }
    Caption { visible: !Mpris.players.values.length; text: "No media players" }
    Repeater {
        model: Mpris.players
        Column {
            id: track
            required property var modelData
            width: root.width; spacing: 8
            readonly property var player: modelData
            readonly property bool timed: player.lengthSupported && player.positionSupported && player.length > 0
            readonly property bool visualizing: player === Desktop.player && player.isPlaying
            readonly property string art: /^(file|https):/.test(player.trackArtUrl) ? player.trackArtUrl : ""
            Squircle {
                width: parent.width; height: 148
                Image {
                    anchors.fill: parent; source: track.art; sourceSize: Qt.size(12, 8)
                    asynchronous: true; smooth: true; opacity: 0.26
                }
                Image {
                    id: cover
                    x: 12; y: 12; width: 124; height: 124; sourceSize: Qt.size(248, 248)
                    fillMode: Image.PreserveAspectFit; asynchronous: true; source: track.art
                }
                Squircle { anchors.fill: parent; inverted: true; color: Desktop.base }
                Column {
                    x: cover.status === Image.Ready ? 150 : 16; y: 18; width: parent.width - x - 12; spacing: 4
                    Caption { width: parent.width; text: track.player.identity; mono: true; color: Desktop.accent }
                    Caption { width: parent.width; text: track.player.trackTitle || "Unknown track"; font.pixelSize: 18; font.bold: true }
                    Caption { width: parent.width; text: track.player.trackArtist || track.player.trackAlbum }
                    Row {
                        visible: track.visualizing && root.bins.length >= 32
                        width: parent.width; height: 40; spacing: 2
                        Repeater {
                            model: 32
                            Rectangle {
                                required property int index
                                width: (parent.width - 64) / 32; height: Math.max(2, (root.bins[index] || 0) * 0.32)
                                anchors.verticalCenter: parent.verticalCenter; radius: 2; color: Desktop.accent
                                Behavior on height { NumberAnimation { duration: 55 } }
                            }
                        }
                    }
                }
            }
            Row {
                visible: track.timed; width: parent.width; spacing: 6
                Timer {
                    interval: 500; repeat: true; running: track.timed && track.player.isPlaying
                    onTriggered: track.player.positionChanged()
                }
                Caption { width: 48; height: seek.height; mono: true; text: Desktop.duration(seek.value) }
                Slider {
                    id: seek
                    width: parent.width - 108; height: 28; enabled: track.player.canSeek
                    to: track.timed ? track.player.length : 1
                    value: track.timed ? track.player.position : 0
                    live: false
                    onMoved: if (enabled && !pressed) track.player.position = value
                    onPressedChanged: if (!pressed && enabled) track.player.position = value
                    background: Rectangle {
                        x: seek.leftPadding; y: (seek.height - height) / 2
                        width: seek.availableWidth; height: 5; radius: 3; color: Desktop.card
                        Rectangle { width: seek.visualPosition * parent.width; height: parent.height; radius: 3; color: Desktop.accent }
                    }
                    handle: Rectangle {
                        x: seek.leftPadding + seek.visualPosition * (seek.availableWidth - width)
                        y: (seek.height - height) / 2; width: 12; height: 12; radius: 6; color: Desktop.text
                    }
                }
                Caption { width: 48; height: seek.height; mono: true; horizontalAlignment: Text.AlignRight; text: Desktop.duration(seek.to) }
            }
            Row {
                width: parent.width; spacing: 8
                Tile { width: 64; glyphName: "󰒮"; Accessible.name: "Previous"; enabled: track.player.canGoPrevious; onClicked: track.player.previous() }
                Tile {
                    width: parent.width - 144; active: track.player.isPlaying; enabled: track.player.canTogglePlaying
                    text: active ? "Pause" : "Play"; onClicked: track.player.togglePlaying()
                }
                Tile { width: 64; glyphName: "󰒭"; Accessible.name: "Next"; enabled: track.player.canGoNext; onClicked: track.player.next() }
            }
        }
    }
}
