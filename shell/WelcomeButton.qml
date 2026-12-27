// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

Rectangle {
    id: button
    property string label: ""
    property string glyph: ""
    property string tip: ""
    property color accent: Hub.gold
    property bool primary: false
    property bool flat: false
    property bool selected: false
    property bool option: false
    property real unit: 1
    property bool compact: false
    signal clicked()

    activeFocusOnTab: true
    Accessible.role: option ? Accessible.RadioButton : Accessible.Button
    Accessible.name: tip || label
    Accessible.checkable: option
    Accessible.checked: selected
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked() }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) clicked() }
    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked() }
    implicitWidth: label ? content.implicitWidth + (primary?48:32)*unit : height
    implicitHeight: Math.max(44,(primary?54:48)*unit)
    radius: primary ? height/2 : Math.min(15, height*.32)
    readonly property bool hot: hit.containsMouse || activeFocus
    readonly property color ink: primary ? Hub.ink : selected || hot ? accent : Hub.pale
    color: primary ? (hit.pressed ? Qt.darker(accent,1.12) : hot ? Qt.lighter(accent,1.12) : accent)
                   : Qt.alpha(accent,hit.pressed?.23:selected?.14:hot?.105:flat?0:.034)
    border.color: Qt.alpha(accent,selected?.84:hot?.57:.23)
    border.width: primary || flat && !hot ? 0 : 1
    Behavior on color { ColorAnimation {duration:120} }
    Row {
        id: content
        anchors.centerIn: parent
        spacing: Math.round((button.primary?14:9)*button.unit)
        layoutDirection: button.primary ? Qt.RightToLeft : Qt.LeftToRight
        Glyph {
            visible: !!button.glyph && (!button.compact || !button.label)
            name: button.glyph; ink: button.ink
            width: Math.round((button.primary?19:21)*button.unit)
            anchors.verticalCenter: parent.verticalCenter
        }
        Caption {
            visible: !!text
            anchors.verticalCenter: parent.verticalCenter
            text: button.label
            font.weight: button.selected || button.primary ? Font.DemiBold : Font.Medium
            font.pixelSize: Math.round((button.primary?18:16)*button.unit)
            color: button.ink
        }
    }
    Rectangle {
        visible: button.activeFocus
        anchors.fill: parent; anchors.margins: -4; radius: button.radius+4
        color: "transparent"; border.width: 2; border.color: Hub.pale
    }
    HintArea { id:hit; tip:button.tip; onClicked:button.clicked() }
}
