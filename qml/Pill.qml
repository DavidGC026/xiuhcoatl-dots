import QtQuick

Rectangle {
    id: control
    property string text: ""
    property string glyph: ""
    property string hint: text
    property color gold: "#ffd881"
    property bool selected: false
    property bool flat: false
    property bool filledIcon: false
    property bool keyFocus: false
    property real u: 1
    property real size: 16
    property alias hovered: area.containsMouse
    signal triggered()
    implicitHeight: 42*u
    implicitWidth: text.length ? content.implicitWidth+34*u : height
    radius: height/2
    scale: area.pressed ? .95 : 1
    color: selected ? gold : area.containsMouse || keyFocus ? Qt.alpha(gold,.115) : flat?"transparent":Qt.rgba(.12,.085,.105,.69)
    border.width: selected ? 0 : keyFocus?2:1
    border.color: keyFocus ? gold : area.containsMouse?Qt.alpha(gold,.62):flat?"transparent":Qt.alpha(gold,.24)
    opacity: enabled?1:.28
    Behavior on color {ColorAnimation {duration: 105}}
    Behavior on scale {NumberAnimation {duration: 75}}
    Accessible.name: hint
    Accessible.role: Accessible.Button
    Accessible.onPressAction: triggered()
    Row {
        id: content
        anchors.centerIn: parent
        spacing: 9*u
        Glyph {
            visible: control.glyph.length>0
            width: (control.text.length ? 17 : 22)*u
            height: width
            anchors.verticalCenter: parent.verticalCenter
            name: control.glyph
            ink: selected?"#190f0b":control.gold
            solid: control.filledIcon
        }
        Caption {
            visible: control.text.length>0
            text: control.text
            font.pixelSize: control.size*u
            color: selected ? "#1a0e0c" : area.containsMouse||keyFocus? control.gold:"#efdfd7"
            font.weight: selected ? Font.DemiBold:Font.Medium
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: control.triggered()
    }
}
