import QtQuick

Rectangle {
    id:line
    property string title:""
    property string detail:""
    property string glyph:""
    property bool active:false
    property bool warning:false
    property bool showEnd:true
    property bool toggle:false
    property bool small:false
    property color accent: warning?"#ff657b":Hub.gold
    signal clicked()
    signal alternate()
    implicitWidth:parent?.width || 200
    implicitHeight:small?48:detail.length?65:54
    radius:16
    color:Qt.alpha(accent,hit.pressed?.165:hit.containsMouse?.113:active?.075:.034)
    border.color:Qt.alpha(accent,active?.38:hit.containsMouse?.35:.125)
    border.width:1
    opacity:enabled?1:.52
    Behavior on color {ColorAnimation {duration:105}}
    Glyph {
        id:sign
        name:line.glyph; ink:line.accent;width:line.small?18:22
        x:14;anchors.verticalCenter:parent.verticalCenter
        visible:name.length>0
    }
    Column {
        x:sign.visible?sign.x+sign.width+11:14; spacing:3
        width:parent.width-x-(end.visible?35:sw.visible?60:11)
        anchors.verticalCenter:parent.verticalCenter
        Caption { width:parent.width; text:line.title; font.pixelSize:line.small?15:16; color:line.warning?line.accent:Hub.pale }
        Caption { visible:line.detail.length>0; width:parent.width; text:line.detail; font.weight:Font.Normal; font.pixelSize:14; color:line.active?line.accent:Hub.muted }
    }
    Glyph {
        id:end; name:line.active?"check":"forward"; ink:line.active?line.accent:Hub.muted
        visible:line.showEnd && !line.toggle; width:17
        anchors.verticalCenter:parent.verticalCenter; anchors.right:parent.right; anchors.rightMargin:14
    }
    Rectangle {
        id:sw
        visible:line.toggle
        width:36;height:20; radius:10;color:line.active?line.accent:"#60484a"
        anchors.verticalCenter:parent.verticalCenter; anchors.right:parent.right; anchors.rightMargin:14
        Rectangle {
            width:14;height:14;radius:7;y:3;x:line.active?19:3;color:line.active?Hub.ink:Hub.pale
            Behavior on x {NumberAnimation {duration:100}}
        }
    }
    Accessible.role:line.toggle?Accessible.Switch:Accessible.Button
    Accessible.name:line.title
    Accessible.onPressAction:line.clicked()
    MouseArea {
        id:hit;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
        acceptedButtons:Qt.RightButton|Qt.LeftButton
        onClicked:e=>{if(e.button===Qt.LeftButton)line.clicked();else line.alternate()}
    }
}
