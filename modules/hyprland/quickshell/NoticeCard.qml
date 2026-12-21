import QtQuick
import Quickshell.Services.Notifications

Rectangle {
    id: card
    required property var note
    readonly property bool live: !!note?.tracked
    readonly property var primary: note?.actions?.find(a => a.identifier === "default")
    implicitHeight: content.height + 24
    radius: 14
    color: Desktop.card
    MouseArea {
        anchors.fill: parent
        enabled: !!card.primary
        cursorShape: Qt.PointingHandCursor
        onClicked: { card.primary.invoke(); Desktop.page = ""; }
    }
    Column {
        id: content
        x: 14; y: 12; width: parent.width - 28; spacing: 5
        Row {
            width: parent.width
            Caption {
                width: parent.width - 36; height: 34
                mono: true; color: card.note?.urgency === NotificationUrgency.Critical ? Desktop.alert : Desktop.accent
                text: (card.note?.appName || "Notification").toUpperCase()
            }
            Tile {
                compact: true; width: 36; glyphName: "󰅖"; Accessible.name: "Dismiss"
                onClicked: {
                    if (card.live) card.note.dismiss();
                    else Notices.history = Notices.history.filter(item => item !== card.note);
                }
            }
        }
        Image {
            source: card.note?.image ?? ""; visible: status === Image.Ready
            width: parent.width; height: 96; fillMode: Image.PreserveAspectFit
        }
        Caption {
            width: parent.width; text: card.note?.summary ?? ""; font.weight: Font.Bold
            wrapMode: Text.Wrap; maximumLineCount: 2; visible: !!text
        }
        Caption {
            width: parent.width; text: card.note?.body ?? ""; color: Desktop.muted
            wrapMode: Text.Wrap; maximumLineCount: 4; visible: !!text
        }
        Flow {
            width: parent.width; spacing: 5
            Repeater {
                model: card.note?.actions?.filter(a => a.identifier !== "default") ?? []
                Tile {
                    required property var modelData
                    compact: true; width: Math.min(implicitWidth, content.width)
                    text: modelData.text || "Open"; active: true
                    onClicked: { modelData.invoke(); Desktop.page = ""; }
                }
            }
        }
    }
}
