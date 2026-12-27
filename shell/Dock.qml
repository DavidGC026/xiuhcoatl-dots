import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id:dock
    required property var monitor
    readonly property bool busy:(monitor?.activeWorkspace?.toplevels?.values?.length || 0)>0
    readonly property bool open:!busy || up
    readonly property real u:Math.min(Math.max(.75,Math.min(1.25,Hub.options.dockSize/100))
                                     *Math.min(1.13,Math.max(.65,Math.min(screen.width/1920,screen.height/1200))),
                                     Math.max(.44,(screen.width-12)/409))
    property bool up:false
    visible:Hub.options.dock
    WlrLayershell.namespace:"xiuhcoatl-dock"
    WlrLayershell.layer:WlrLayer.Top
    WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
    anchors.bottom:true
    exclusionMode:ExclusionMode.Ignore
    color:"transparent"
    implicitWidth:Math.round(409*u)
    // Keep the layer fixed. Resizing a bottom-anchored surface on hover
    // moves it out from under the pointer while Hyprland animates the change.
    implicitHeight:Math.round(114*u)
    mask:Region {item:area}
    Item {
        id:area
        anchors.bottom:parent.bottom
        width:parent.width;height:dock.open?98*dock.u:4
        HoverHandler {
            id:watch
            onHoveredChanged:if(hovered){delay.stop();dock.up=true}else delay.restart()
        }
        Timer {id:delay; interval:335; onTriggered:if(!watch.hovered) dock.up=false}
    }
    Rectangle {
        id:plate
        parent:area
        visible:dock.open
        anchors.horizontalCenter:parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin:14*dock.u
        width:394; height:80
        scale:dock.u
        transformOrigin:Item.Bottom
        radius:29
        color:Qt.alpha("#120b0f",Hub.alpha);border.color:Qt.alpha(Hub.gold,.58);border.width:1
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
                    Behavior on color {ColorAnimation {duration:100}}
                    width:65; height:67; radius:22
                    Item {
                        anchors.centerIn:parent
                        anchors.verticalCenterOffset:-1
                        width:55;height:55
                        Image {
                            visible:!item.button; anchors.fill:parent
                            mipmap:true; smooth:true; sourceSize:Qt.size(118,118)
                            source:item.button?"":"dock/"+item.modelData[0]+".png"
                        }
                        Rectangle {
                            visible:item.button; anchors.fill:parent; radius:28
                            gradient:Gradient {
                                GradientStop {position:0;color:Qt.lighter(Hub.gold,1.07)}
                                GradientStop {position:1;color:Qt.darker(Hub.gold,1.22)}
                            }
                            Glyph {name:"grid";solid:true;ink:Hub.ink;anchors.centerIn:parent; width:30;height:width}
                        }
                    }
                    Rectangle {
                        visible:item.live.length>0;anchors.horizontalCenter:parent.horizontalCenter
                        width:item.live.some(w=>w.activated)?15:6;height:3;radius:2;y:64;color:Hub.gold
                    }
                    // The caption stays outside the hit area and below the
                    // button for the central sphere on the home screen.
                    Rectangle {
                        id:label
                        visible:false
                        anchors.horizontalCenter:parent.horizontalCenter
                        y:-21; width:txt.implicitWidth+22; height:23; radius:11
                        color:"#1c0f14";border.color:Hub.line
                        Caption {
                            id:txt
                            text:item.modelData[2]
                            anchors.centerIn:parent
                            font.pixelSize:Math.max(14,Math.round(11/dock.u))
                            color:Hub.gold
                        }
                    }
                    Timer {
                        id:labelDelay
                        interval:340
                        onTriggered:label.visible=hover.containsMouse && dock.open
                    }
                    // A remote pointer can disconnect without a leave event.
                    Timer {running:label.visible; interval:2400; onTriggered:label.visible=false}
                    MouseArea {
                        id:hover
                        anchors.fill:parent; hoverEnabled:true
                        acceptedButtons:Qt.LeftButton|Qt.MiddleButton|Qt.RightButton
                        cursorShape:Qt.PointingHandCursor
                        onEntered:labelDelay.restart()
                        onExited:{labelDelay.stop();label.visible=false}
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
}
