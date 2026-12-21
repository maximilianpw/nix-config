import QtQuick
import QtQuick.Controls
import Quickshell.Io

Column {
    id: root
    required property real availableHeight
    property var bindings: []
    spacing: 10
    function focusSearch() { search.forceActiveFocus(); }
    function entry(line) {
        const [keys, description] = line.split("  —  ");
        const group = keys.startsWith("[resize]") ? "Resize" : keys.startsWith("HYPER") ? "Launch" :
            /workspace|scratchpad/i.test(description) ? "Workspaces" :
            /window|focus|tab|fullscreen|float/i.test(description) ? "Windows" :
            /screenshot|recording/i.test(description) ? "Capture" : "Desktop";
        return { keys, description, group, search: (line + " " + group).toLowerCase() };
    }
    Process {
        running: true; command: ["keybinds-menu", "--list"]
        stdout: StdioCollector {
            onStreamFinished: root.bindings = text.split("\n").filter(line => line.includes("  —  "))
                .map(root.entry).sort((a, b) => a.group.localeCompare(b.group))
        }
    }
    TextField {
        id: search
        width: parent.width; height: 44; leftPadding: 14
        placeholderText: "Search actions or keys"; placeholderTextColor: Desktop.muted
        font.family: "IBM Plex Sans"; font.pixelSize: 16; color: Desktop.text
        background: Rectangle { radius: 12; color: Desktop.card; border.color: Desktop.accent }
        onTextChanged: list.positionViewAtBeginning()
    }
    ListView {
        id: list
        width: root.width; height: Math.min(540, Math.max(100, root.availableHeight - 54))
        clip: true; boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        model: root.bindings.filter(row => search.text.trim().toLowerCase().split(/\s+/).every(word => row.search.includes(word)))
        delegate: Column {
            required property var modelData
            required property int index
            width: list.width - 10
            Caption {
                visible: index === 0 || list.model[index-1]?.group !== modelData.group
                height: 38; mono: true; color: Desktop.accent; text: modelData.group.toUpperCase()
            }
            Row {
                width: parent.width
                Caption { height: 32; width: parent.width * 0.54; text: modelData.description }
                Caption { height: 32; width: parent.width * 0.46; mono: true; horizontalAlignment: Text.AlignRight; text: modelData.keys }
            }
        }
        Caption { anchors.centerIn: parent; visible: !list.count; text: root.bindings.length ? "No matching shortcuts" : "No shortcuts available" }
    }
}
