import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: desk
    WlrLayershell.namespace:"xiuhcoatl-fondo"
    WlrLayershell.layer:WlrLayer.Background
    WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
    anchors {left:true;top:true;right:true;bottom:true}
    exclusionMode:ExclusionMode.Ignore
    color:Hub.paper
    Image {
        id:picture
        anchors.fill:parent
        source:"file://"+(Hub.options.wallpaper || Hub.defaultWall)
        fillMode:Image.PreserveAspectCrop
        sourceSize.width:Math.max(1200,Math.ceil(desk.width*1.2))
        asynchronous:true
        cache:false
        retainWhileLoading:true
    }
    Rectangle {
        anchors.fill:parent; visible:picture.status===Image.Error
        gradient:Gradient {
            GradientStop {position:0;color:"#1c0b15"}
            GradientStop {position:.46;color:"#40101b"}
            GradientStop {position:1;color:"#0e090f"}
        }
        Mark { width:Math.min(parent.width*.25,parent.height*.18); y:parent.height*.19; anchors.horizontalCenter:parent.horizontalCenter }
    }
    MouseArea {
        anchors.fill:parent
        acceptedButtons:Qt.LeftButton|Qt.RightButton
        onClicked:e=>{ if(e.button===Qt.RightButton) Hub.toggle("settings",desk.screen.name) }
        onDoubleClicked:e=>{ if(e.button===Qt.LeftButton) Hub.act(["apps"]) }
    }
    Loader {
        id:clockLoader
        active:Hub.options.clockStyle!=="off"
        readonly property real u:Math.min(1.16,Math.max(.52,Math.min(desk.width/1920,desk.height/1200)))
        scale:u
        readonly property bool onLeftSide:Hub.options.clockCorner==="left"
        transformOrigin:onLeftSide?Item.TopLeft:Item.TopRight
        x:onLeftSide?Math.max(20,40*u):parent.width-width-Math.max(20,40*u)
        y:Math.max(61,76*u)
        sourceComponent:Component {
            Rectangle {
                id:clock
                property bool analog:Hub.options.clockStyle==="heraldico"
                width:268; height:analog?336:145
                color:Qt.alpha("#110a0e",Hub.alpha);border.width:1;border.color:clockMouse.containsMouse?Hub.gold:Qt.alpha(Hub.gold,.65)
                radius:24
                Rectangle {
                    anchors.fill:parent; anchors.margins:5
                    border.width:1; border.color:"#513223"; radius:20; color:"transparent"
                }
                Herald {
                    id:dial
                    anchors.horizontalCenter:parent.horizontalCenter
                    width:clock.analog?213:0; height:width; y:16; visible:clock.analog
                }
                Column {
                    anchors.horizontalCenter:parent.horizontalCenter
                    y:clock.analog?238:20
                    spacing:clock.analog?5:9
                    Caption {
                        anchors.horizontalCenter:parent.horizontalCenter
                        text:Hub.fmt("dddd").toLocaleUpperCase(Hub.locale)
                        font.pixelSize:clock.analog?13:14; font.letterSpacing:2.2; color:Hub.gold
                    }
                    Caption {
                        anchors.horizontalCenter:parent.horizontalCenter
                        text:Hub.fmt(Hub.options.seconds?"HH:mm:ss":"HH:mm")
                        font.family:Hub.tech; font.pixelSize:clock.analog?23:32
                        color:"#fff2d6";font.letterSpacing:1.2
                    }
                    Item {
                        width:190; height:7
                        anchors.horizontalCenter:parent.horizontalCenter
                        Rectangle {height:1;width:78;y:3; color:Hub.line}
                        Rectangle {height:1;width:78;y:3;anchors.right:parent.right;color:Hub.line}
                        Rectangle {width:6;height:6;rotation:45;anchors.centerIn:parent;color:Hub.gold}
                        Rectangle {width:3;height:3;rotation:45;x:84;y:2;color:Hub.red}
                        Rectangle {width:3;height:3;rotation:45;x:103;y:2;color:Hub.red}
                    }
                    Caption {
                        anchors.horizontalCenter:parent.horizontalCenter
                        text:Hub.fmt("d 'de' MMMM '·' yyyy")
                        font.pixelSize:15; color:"#e4cdb7"
                    }
                }
                MouseArea {
                    id:clockMouse;anchors.fill:parent;hoverEnabled:true
                    cursorShape:Qt.PointingHandCursor
                    acceptedButtons:Qt.LeftButton|Qt.RightButton
                    onClicked:ev=>Hub.toggle(ev.button===Qt.LeftButton?"calendar":"clocks",desk.screen.name)
                }
            }
        }
    }
}
