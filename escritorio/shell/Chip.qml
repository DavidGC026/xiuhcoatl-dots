import QtQuick
import QtQuick.Controls as QQC

Rectangle {
    id: chip
    property string text: ""
    property string glyph: ""
    property alias batteryLevel: symbol.batteryLevel
    property string tip: ""
    property bool active: false
    property bool solid: false
    property bool plain: false
    property bool destructive: false
    property bool fill: false
    property color accent: destructive ? "#ff667b" : Hub.gold
    property color fg: solid ? Hub.ink : active || mouse.containsMouse ? accent : Hub.pale
    property int size: 15
    property int icon: 20
    property int pad: text ? 13 : 0
    readonly property bool hovered: mouse.containsMouse
    signal clicked()
    signal alternate()
    signal scrolled(int amount)
    implicitWidth: text ? content.implicitWidth+pad*2 : height
    implicitHeight: 38
    radius: Math.min(14,height*.38)
    color: solid ? (hovered?Qt.lighter(accent,1.09):accent) :
            Qt.alpha(accent,mouse.pressed?.21:hovered?.15:active?.105:plain?0:.05)
    border.width: plain && !active || solid ? 0:1
    border.color: Qt.alpha(accent,active?.42:hovered?.42:.14)
    opacity: enabled?1:.42
    Behavior on color {ColorAnimation {duration:100}}
    Row {
        id:content
        anchors.centerIn:parent
        spacing:7
        Glyph {
            id:symbol
            anchors.verticalCenter:parent.verticalCenter
            visible:chip.glyph.length>0
            width:chip.icon; height:width; ink:chip.fg; name:chip.glyph; solid:chip.fill
        }
        Caption {
            visible:chip.text.length>0
            anchors.verticalCenter:parent.verticalCenter
            font.pixelSize:chip.size; color:chip.fg; text:chip.text
        }
    }
    Accessible.role:Accessible.Button
    Accessible.name:tip || text
    Accessible.onPressAction:clicked()
    MouseArea {
        id:mouse
        anchors.fill:parent
        hoverEnabled:true
        cursorShape:Qt.PointingHandCursor
        acceptedButtons:Qt.LeftButton|Qt.MiddleButton|Qt.RightButton
        onClicked: ev=>{ if(ev.button===Qt.LeftButton)chip.clicked();else chip.alternate() }
        onWheel: wheel=>chip.scrolled(Math.sign(wheel.angleDelta.y))
    }
    QQC.ToolTip.visible: hovered && tip.length>0 && !mouse.pressed
    QQC.ToolTip.text: tip
    QQC.ToolTip.delay: 550
}
