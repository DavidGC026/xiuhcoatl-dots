//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Hyprland

ShellRoot {
    Variants {
        model: Quickshell.screens
        delegate: Scope {
            id: output
            required property var modelData
            readonly property var mon: Hyprland.monitorFor(modelData)
            Desktop { screen:output.modelData }
            Bar { screen:output.modelData; monitor:output.mon }
            Dock { screen:output.modelData; monitor:output.mon }
            Panels { screen:output.modelData; outputName:output.modelData.name }
            HeadsUp { screen:output.modelData; outputName:output.modelData.name }
        }
    }
}
