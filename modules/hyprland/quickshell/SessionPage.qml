import QtQuick
import Quickshell
import Quickshell.Io

Column {
    id: root
    spacing: 8
    property var actions: []
    property var pending: null
    property int remaining: 0
    readonly property var icons: ({lock: "󰌾", logout: "󰍃", hibernate: "󰒲", reboot: "󰜉", shutdown: "󰐥", suspend: "󰤄"})
    FileView {
        path: Qt.resolvedUrl("session-actions.json")
        onLoaded: root.actions = JSON.parse(text())
    }
    function shortcut(key) {
        const action = actions.find(a => a.keybind === key.toLowerCase());
        if (!action || pending) return false;
        choose(action);
        return true;
    }
    function choose(action) {
        if (["logout", "reboot", "shutdown"].includes(action.label)) {
            pending = action;
            remaining = 3;
            cancel.forceActiveFocus();
        } else run(action);
    }
    function run(action) {
        // Commands come only from the Nix-store session-actions manifest.
        if (action.label === "lock") Desktop.launch([action.action]);
        else Quickshell.execDetached(["sh", "-c", action.action]);
        Desktop.page = "";
    }
    Timer {
        running: !!root.pending && Desktop.page === "session"
        repeat: true; interval: 1000
        onTriggered: if (--root.remaining === 0) root.run(root.pending)
    }
    Grid {
        visible: !root.pending
        columns: 2; spacing: 8
        Repeater {
            model: root.actions
            Tile {
                required property var modelData
                width: (root.width - 8) / 2
                text: modelData.text; glyphName: root.icons[modelData.label]; detail: modelData.keybind.toUpperCase()
                danger: modelData.label === "shutdown"
                onClicked: root.choose(modelData)
            }
        }
    }
    Caption {
        visible: !!root.pending
        text: (root.pending?.text ?? "") + " in " + root.remaining + "…"
        color: Desktop.alert; font.pixelSize: 18
    }
    Tile { id: cancel; width: root.width; visible: !!root.pending; text: "Cancel"; onClicked: root.pending = null }
}
