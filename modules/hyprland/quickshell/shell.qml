import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    IpcHandler {
        target: "bar"

        function refresh(feature: string): void {
            Desktop.refresh(feature);
        }

        function toggleLayout(): void {
            Desktop.cycleLayout();
        }
    }

    Variants {
        model: Quickshell.screens

        Bar {
            required property var modelData
            screen: modelData
        }
    }
}
