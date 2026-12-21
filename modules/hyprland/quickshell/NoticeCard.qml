import QtQuick
import Quickshell.Services.Notifications

Squircle {
    id: card
    required property var note
    property bool popup: false
    readonly property var primary: note?.actions?.find(a => a.identifier === "default")
    readonly property bool critical: note?.urgency === NotificationUrgency.Critical
    implicitHeight: content.implicitHeight + 18
    radius: 20
    color: Desktop.card
    MouseArea {
        anchors.fill: parent
        enabled: !!card.primary
        cursorShape: Qt.PointingHandCursor
        onClicked: { card.primary.invoke(); Desktop.page = ""; }
    }
    Column {
        id: content
        x: 13; y: 9; width: parent.width - 26; spacing: 7
        Row {
            width: parent.width; spacing: 10
            Image {
                id: thumbnail
                source: card.note?.image ?? ""; visible: status === Image.Ready
                width: 40; height: 40; sourceSize: Qt.size(80, 80)
                fillMode: Image.PreserveAspectFit
                anchors.verticalCenter: parent.verticalCenter
            }
            Column {
                width: parent.width - (thumbnail.visible ? thumbnail.width + parent.spacing : 0)
                spacing: 2
                Caption {
                    width: parent.width - 24; font.pixelSize: 11
                    color: card.critical ? Desktop.alert : Desktop.muted
                    text: card.note?.appName || "Notification"
                }
                Caption {
                    width: parent.width - 24; text: card.note?.summary ?? ""; font.weight: Font.DemiBold
                    wrapMode: Text.Wrap; maximumLineCount: 2; visible: !!text
                }
                Caption {
                    width: parent.width; text: card.note?.body ?? ""; color: Desktop.accent
                    font.pixelSize: 13; wrapMode: Text.Wrap; maximumLineCount: card.popup ? 2 : 4; visible: !!text
                }
            }
        }
        Flow {
            width: parent.width; spacing: 5
            Repeater {
                model: card.note?.actions?.filter(a => a.identifier !== "default") ?? []
                Tile {
                    required property var modelData
                    compact: true; width: Math.min(implicitWidth, content.width); height: 28
                    text: modelData.text || "Open"; active: true
                    onClicked: { modelData.invoke(); Desktop.page = ""; }
                }
            }
        }
    }
    Tile {
        anchors.right: parent.right; anchors.rightMargin: 5; y: 4
        compact: true; width: 28; height: 28; glyphName: "󰅖"; tint: hovered ? Desktop.text : Desktop.muted
        Accessible.name: "Dismiss"
        onClicked: {
            if (card.note.tracked) card.note.dismiss();
            else Notices.history = Notices.history.filter(item => item !== card.note);
        }
    }
}
