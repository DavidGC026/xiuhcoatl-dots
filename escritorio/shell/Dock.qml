import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id:dock
    required property var monitor
    readonly property bool busy:(monitor?.activeWorkspace?.toplevels?.values?.length || 0)>0
    readonly property bool open:!busy || up
    readonly property real u:Math.min(1.13,Math.max(.65,Math.min(screen.width/1920,screen.height/1200)))
    property bool up:false
    property string name:""
    visible:Hub.options.dock
    WlrLayershell.namespace:"xiuhcoatl-dock"
    WlrLayershell.layer:WlrLayer.Top
    WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
    anchors.bottom:true
    exclusionMode:ExclusionMode.Ignore
    color:"transparent"
    implicitWidth:Math.round(409*u)
    implicitHeight:open ? Math.round((name?139:98)*u) : 4
    mask:Region {item:area}
    Item {
        id:area
        anchors.bottom:parent.bottom
        width:parent.width;height:dock.open?98*dock.u:4
        HoverHandler {
            id:watch
            onHoveredChanged:if(hovered){delay.stop();dock.up=true}else delay.restart()
        }
        Timer {id:delay; interval:335; onTriggered:if(!watch.hovered){dock.up=false;dock.name=""}}
    }
    Rectangle {
        id:plate
        visible:dock.open
        anchors.horizontalCenter:parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin:14*dock.u
        width:394; height:80
        scale:dock.u
        transformOrigin:Item.Bottom
        radius:29
        color:"#f9120b0f";border.color:"#955c39";border.width:1
        Rectangle {anchors.fill:parent; anchors.margins:4;radius:26;color:"transparent";border.color:"#473022"}
        Row {
            anchors.centerIn:parent;spacing:8
            Repeater {
                model:[
                    ["kitty","kitty","Terminal",["kitty"]],
                    ["tanatl","com.dvguzman.tanatl","Tanatl",["com.dvguzman.tanatl","tanatl"]],
                    ["apps","","Aplicaciones",[]],
                    ["temoa","com.dvg.browser","Temoa",["temoa","com.dvg.browser","dvg-browser"]],
                    ["tools","dvg-software","Software",["dvg-software","com.dvg.software"]]
                ]
                delegate:Rectangle {
                    id:item
                    required property var modelData
                    readonly property bool button:modelData[0]==="apps"
                    readonly property var live:button?[]:ToplevelManager.toplevels.values.filter(w=>modelData[3].includes(w.appId.toLowerCase()))
                    color:hover.containsMouse?Hub.soft:"transparent"
                    width:65; height:67; radius:22
                    Item {
                        anchors.centerIn:parent
                        anchors.verticalCenterOffset:hover.containsMouse?-4:-1
                        width:55;height:55
                        scale:hover.containsMouse?1.085:1
                        Behavior on anchors.verticalCenterOffset {NumberAnimation {duration:125;easing.type:Easing.OutQuad}}
                        Behavior on scale {NumberAnimation {duration:130;easing.type:Easing.OutQuad}}
                        Image {
                            visible:!item.button; anchors.fill:parent
                            mipmap:true; smooth:true; sourceSize:Qt.size(118,118)
                            source:item.button?"":"dock/"+item.modelData[0]+".png"
                        }
                        Rectangle {
                            visible:item.button; anchors.fill:parent; radius:28
                            gradient:Gradient {
                                GradientStop {position:0;color:"#ffde96"}
                                GradientStop {position:1;color:"#e5a848"}
                            }
                            Glyph {name:"grid";solid:true;ink:Hub.ink;anchors.centerIn:parent; width:30;height:width}
                        }
                    }
                    Rectangle {
                        visible:item.live.length>0;anchors.horizontalCenter:parent.horizontalCenter
                        width:item.live.some(w=>w.activated)?15:6;height:3;radius:2;y:64;color:Hub.gold
                    }
                    MouseArea {
                        id:hover
                        anchors.fill:parent; hoverEnabled:true
                        acceptedButtons:Qt.LeftButton|Qt.MiddleButton|Qt.RightButton
                        cursorShape:Qt.PointingHandCursor
                        onEntered:dock.name=item.modelData[2]
                        onExited:if(dock.name===item.modelData[2]) dock.name=""
                        onClicked:ev=>{
                            if(item.button) Hub.act([ev.button===Qt.LeftButton?"apps":"personalizar"])
                            else if(item.live.length>0 && ev.button===Qt.LeftButton) {
                                const next=(item.live.findIndex(w=>w.activated)+1)%item.live.length
                                item.live[next].activate()
                            } else Hub.launch(["gtk-launch",item.modelData[1]])
                        }
                    }
                }
            }
        }
    }
    Rectangle {
        visible:dock.name!=="" && dock.open
        anchors.horizontalCenter:parent.horizontalCenter
        anchors.top:parent.top
        width:txt.implicitWidth+28; height:32; radius:12
        scale:Math.max(.80,dock.u)
        transformOrigin:Item.Top
        color:"#f8180e12";border.color:Hub.line
        Caption {id:txt; text:dock.name; anchors.centerIn:parent;font.pixelSize:15; color:Hub.gold}
    }
}
