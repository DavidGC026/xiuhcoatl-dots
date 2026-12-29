// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Quickshell

MouseArea {
    id: area
    property string tip: ""
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    function dismiss() {
        delay.stop()
        display.stop()
    }
    onEntered: if (tip && !pressed) delay.restart()
    onExited: dismiss()
    onPressed: dismiss()
    onWheel: dismiss()
    onCanceled: dismiss()
    onVisibleChanged: if (!visible) dismiss()
    onEnabledChanged: if (!enabled) dismiss()
    Timer {
        id: delay
        interval: 750
        onTriggered: if (area.containsMouse && !area.pressed && area.tip) display.restart()
    }
    Timer { id: display; interval: 3500 }
    Connections {
        target: delay.running || display.running ? Hub : null
        function onPageChanged() { area.dismiss() }
    }

    // Un ToolTip dentro de la barra de 48 px se superpone al botón.
    // La ventana de ayuda queda fuera del control y no recibe entrada.
    LazyLoader {
        active: display.running && area.containsMouse && !!area.tip
        PopupWindow {
            anchor.item: area
            anchor.edges: Edges.Bottom
            anchor.gravity: Edges.Bottom
            // Ampliar el ancla deja 8 px entre la barra y la ayuda.
            anchor.margins { top: -15; bottom: -15 }
            anchor.adjustment: PopupAdjustment.SlideX | PopupAdjustment.FlipY
            visible: true
            grabFocus: false
            mask: Region {}
            color: "transparent"
            implicitWidth: Math.min(448, area.Screen.width, Math.ceil(label.implicitWidth) + 54)
            implicitHeight: 34
            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                radius: 11
                color: Hub.ink
                border.color: Qt.alpha(Hub.gold, .52)
                Rectangle {
                    x: 13; width: 6; height: 6; rotation: 45
                    anchors.verticalCenter: parent.verticalCenter
                    color: Hub.gold
                }
                Caption {
                    id: label
                    x: 27; width: parent.width - 38
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: 14
                    color: Hub.pale
                    text: area.tip.replace(/\s+/g, " ").trim()
                }
            }
        }
    }
}
