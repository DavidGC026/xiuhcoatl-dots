import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id:hud
    required property string outputName
    readonly property bool isMeter:Hub.osdIcon.length>0
    WlrLayershell.namespace:"xiuhcoatl-aviso"
    WlrLayershell.layer:WlrLayer.Overlay
    WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
    exclusionMode:ExclusionMode.Ignore
    anchors {top:true;right:true}
    margins {top:62;right:15}
    visible:outputName===(Hub.activeScreen?.name || Hub.mainScreen) && (isMeter || (!!Hub.popup && !Hub.page))
    color:"transparent"
    implicitWidth:isMeter?315:394
    implicitHeight:isMeter?67:note.implicitHeight
    mask:Region {item:hud.isMeter?null:note}
    Notice {
        id:note;visible:!hud.isMeter;notice:Hub.popup
        floating:true; anchors.fill:parent
    }
    Rectangle {
        visible:hud.isMeter; anchors.fill:parent;radius:21;color:"#f8160b11";border.color:Hub.line
        Glyph {
            x:19; anchors.verticalCenter:parent.verticalCenter;width:24
            name:Hub.osdIcon==="brightness"?"sun":Hub.osdIcon==="mic"?"voice":Hub.osdValue<0?"mute":"volume"
        }
        Rectangle {
            anchors.verticalCenter:parent.verticalCenter;x:58;width:174;height:8;radius:4;color:"#603136"
            Rectangle {
                width:parent.width*Math.max(0,Math.min(100,Hub.osdValue))*.01
                height:parent.height;radius:4;color:Hub.gold
            }
        }
        Caption {
            anchors.right:parent.right;anchors.rightMargin:18;anchors.verticalCenter:parent.verticalCenter
            text:Hub.osdValue<0?"Mudo":Hub.osdValue+"%";font.pixelSize:17;color:Hub.gold
        }
    }
}
