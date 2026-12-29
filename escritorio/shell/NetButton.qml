// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

Chip {
    id: button
    activeFocusOnTab: true
    implicitHeight: 42
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()
    Rectangle {
        anchors.fill: parent; anchors.margins: -2
        color: "transparent"; border.width: 2; border.color: Hub.pale
        radius: button.radius+2; visible: button.activeFocus
    }
}
