import QtQuick
import QtQuick.Controls

Rectangle {
    id: button

    property string icon: ""
    property string label: ""
    required property string hint
    property color foreground: Desktop.text
    property bool selected: false
    property int labelLimit: 160
    signal clicked
    signal middleClicked
    signal alternate
    signal scrolled(int steps)

    implicitWidth: Math.max(26, content.width + 12)
    implicitHeight: 26
    radius: 13
    color: selected ? Qt.alpha(Desktop.accent, 0.18) : pointer.containsMouse ? Qt.alpha(Desktop.text, 0.12) : "transparent"
    Behavior on color { ColorAnimation { duration: 110 } }
    scale: pointer.pressed ? 0.94 : 1
    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 5
        Text {
            visible: text !== ""
            text: button.icon
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 15
            color: button.foreground
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            visible: text !== ""
            text: button.label
            textFormat: Text.PlainText
            width: Math.min(implicitWidth, button.labelLimit)
            elide: Text.ElideRight
            font.family: "IBM Plex Sans"
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: button.selected ? Desktop.accent : button.foreground
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: event => {
            if (event.button === Qt.RightButton) button.alternate();
            else if (event.button === Qt.MiddleButton) button.middleClicked();
            else button.clicked();
        }
        onWheel: event => {
            if (event.angleDelta.y) button.scrolled(Math.sign(event.angleDelta.y));
        }
    }

    ToolTip.visible: pointer.containsMouse && hint !== "" && Desktop.page === ""
    ToolTip.delay: 450
    ToolTip.text: hint
}
