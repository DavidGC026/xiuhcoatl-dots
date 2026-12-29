import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Wayland

PanelWindow {
    id: bar
    required property var monitor
    readonly property bool wide: width>=1560
    readonly property bool normal: width>=1190
    readonly property bool mini: width<860
    readonly property int activeId: monitor?.activeWorkspace?.id || 1
    readonly property bool occupied: (monitor?.activeWorkspace?.toplevels?.values?.length || 0)>0
    readonly property bool onTop: !Hub.options.autohide || raised || Hub.sheetScreen===screen.name && Hub.page!==""
    property bool raised: false
    property bool trayOpen: false
    readonly property int itemHeight: 34
    function show(name) { Hub.toggle(name,screen.name) }
    function goHome() { Hub.act(["inicio",screen.name]) }
    function ws(number) {
        const found=Hyprland.workspaces.values.find(w=>w.id===number)
        if(found) found.activate()
        else Hyprland.dispatch('hl.dsp.focus({workspace="'+number+'"})')
    }
    WlrLayershell.namespace:"xiuhcoatl-barra"
    WlrLayershell.layer:WlrLayer.Top
    WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
    anchors { left:true; right:true; top:true }
    color:"transparent"
    implicitHeight: onTop ? 48 : 3
    exclusiveZone: Hub.options.autohide ? 0 : 48
    Rectangle {
        anchors.fill:parent
        gradient:Gradient {
            GradientStop {position:0;color:Qt.alpha("#170d10",Hub.alpha)}
            GradientStop {position:1;color:Qt.alpha("#0f090c",Hub.alpha)}
        }
        Rectangle {width:parent.width; height:1; y:parent.height-1; color:bar.onTop?"#705033":"#cf9d56"}
        HoverHandler {
            id:watch
            onHoveredChanged: if(hovered) {hide.stop(); bar.raised=true} else hide.restart()
        }
        Timer {id:hide; interval:440; onTriggered:if(!watch.hovered)bar.raised=false }
        component Split: Rectangle {
            anchors.verticalCenter:parent.verticalCenter
            width:1; height:18; color:"#573b31"
        }
        component ItemButton: Chip {
            anchors.verticalCenter:parent.verticalCenter; height:bar.itemHeight; plain:true; icon:19
        }
        Row {
            id:start
            visible:bar.onTop
            x:bar.mini?6:15; height:bar.height
            spacing:bar.wide?10:5
            Item {
                width:brand.implicitWidth; height:parent.height
                Row {
                id:brand
                spacing:10
                height:parent.height
                Mark {anchors.verticalCenter:parent.verticalCenter;width:28}
                Caption {
                    anchors.verticalCenter:parent.verticalCenter; visible:bar.wide
                    text:"XIUHCÓATL"; color:Hub.gold; font.family:Hub.tech; font.pixelSize:14; font.letterSpacing:1.6
                }
                Item {width:2; height:1; visible:bar.wide}
                }
                MouseArea {
                    anchors.fill:parent
                    cursorShape:Qt.PointingHandCursor
                    onClicked:bar.goHome()
                }
            }
            Split {visible:bar.wide}
            ItemButton {
                text:bar.width>=670?"Inicio":""
                glyph:"house"; active:!bar.occupied
                tip:"Inicio / volver  ·  Alt + F1"
                onClicked:bar.goHome()
                onAlternate:bar.show("settings")
            }
            ItemButton {
                glyph:"grid";fill:true; text:bar.normal?"Aplicaciones":""
                tip:"Aplicaciones  ·  Alt + F2"
                onClicked:Hub.act(["apps"])
                onAlternate:Hub.act(["personalizar"])
            }
            Split { visible:Hub.options.workspaces && !bar.mini }
            Row {
                id:spaces
                readonly property int total:bar.width>=1840?12:bar.wide?9:bar.normal?7:5
                readonly property int offset:bar.activeId<=total?0:bar.activeId-total
                visible:Hub.options.workspaces && !bar.mini
                anchors.verticalCenter:parent.verticalCenter
                spacing:2
                Repeater {
                    model:spaces.total
                    delegate:Rectangle {
                        id:space
                        required property int index
                        readonly property int number:index+1+spaces.offset
                        readonly property var actual:Hyprland.workspaces.values.find(w=>w.id===number)
                        readonly property bool live:(actual?.toplevels?.values?.length||0)>0
                        readonly property bool current:bar.activeId===number
                        width:bar.wide?27:25
                        height:29; radius:9
                        color:current?Hub.gold:select.containsMouse?Hub.soft:"transparent"
                        Caption {
                            anchors.centerIn:parent
                            anchors.verticalCenterOffset:space.live?-1:0
                            font.pixelSize:14
                            font.weight:space.current?Font.DemiBold:Font.Medium
                            text:space.number
                            color:space.current?Hub.ink:space.live||select.containsMouse?Hub.pale:"#aa9088"
                        }
                        Rectangle {
                            visible:space.live
                            anchors.horizontalCenter:parent.horizontalCenter
                            y:height===2?24:23
                            width:space.current?8:4;height:2; radius:1
                            color:space.actual?.urgent?Hub.red:space.current?"#901729":Hub.gold
                        }
                        MouseArea {
                            id:select; anchors.fill:parent;hoverEnabled:true
                            cursorShape:Qt.PointingHandCursor
                            onClicked:if(space.current && space.live)bar.show("windows");else bar.ws(space.number)
                            onWheel:wheel=>bar.ws(Math.min(12,Math.max(1,bar.activeId-Math.sign(wheel.angleDelta.y))))
                        }
                    }
                }
            }
        }
        Rectangle {
            id:time
            readonly property real room:Math.min(bar.width*.5-start.width-start.x,bar.width*.5-status.width-(bar.width-status.x-status.width))*2
            visible:bar.onTop && room>84
            radius:12; height:34; width:when.implicitWidth+22
            color:tm.containsMouse?Hub.soft:"transparent"
            anchors.centerIn:parent
            Row {
                id:when
                anchors.centerIn:parent; spacing:12
                Rectangle {width:6;height:6;rotation:45;color:Hub.red;anchors.verticalCenter:parent.verticalCenter;visible:time.room>148}
                Caption {
                    text:Hub.fmt(time.room>148&&Hub.options.seconds?"HH:mm:ss":"HH:mm")
                    font.family:Hub.tech; font.pixelSize:time.room>148?16:14; font.letterSpacing:1
                    color:Hub.gold
                    anchors.verticalCenter:parent.verticalCenter
                }
                Split {visible:time.room>330}
                Caption {
                    visible:time.room>330
                    text:Hub.cap(Hub.fmt("ddd d 'de' MMM")).replace(/\./g,"")
                    color:Hub.pale;font.pixelSize:15
                    anchors.verticalCenter:parent.verticalCenter
                }
            }
            MouseArea {
                id:tm; anchors.fill:parent; hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                acceptedButtons:Qt.LeftButton|Qt.RightButton
                onClicked:e=>bar.show(e.button===Qt.LeftButton?"calendar":"clocks")
            }
        }
        Row {
            id:status
            visible:bar.onTop
            anchors.right:parent.right; anchors.rightMargin:bar.mini?6:14
            spacing:bar.wide?6:2
            height:parent.height
            ItemButton {
                visible:bar.wide && Hub.weatherText.length>0
                glyph:Hub.weatherIcon;text:Hub.weatherText;fg:Hub.gold
                tip:Hub.weatherSummary+"  ·  Open-Meteo  "+Hub.weatherTime
                onClicked:bar.show("calendar")
            }
            ItemButton {
                visible:Hub.isRecording && Hub.canPause
                width:bar.mini?34:Hub.elapsed.length>5?110:88
                glyph:Hub.paused?"play":"pause";fill:true; active:true;destructive:!Hub.paused
                text:bar.mini?"":Hub.elapsed
                tip:(Hub.paused?"Reanudar":"Pausar")+" · "+Hub.elapsed
                onClicked:Hub.run(["record",Hub.paused?"resume":"pause"])
                onAlternate:bar.show("recorder")
            }
            ItemButton {
                visible:Hub.isRecording
                glyph:Hub.capture.phase==="saving"?"disk":"stop"; fill:true; solid:true; destructive:true
                enabled:Hub.capture.phase!=="saving"
                tip:"Detener grabación · Impr Pant"
                onClicked:Hub.run(["record","stop"])
            }
            ItemButton {
                visible:Hub.updateCount>0 && bar.normal && (!Hub.isRecording || bar.wide)
                glyph:"updates";text:bar.wide?String(Hub.updateCount):"";pad:6;fg:Hub.gold
                tip:Hub.updateCount+" actualizaciones disponibles"
                onClicked:bar.show("updates")
            }
            ItemButton {
                visible:!!Hub.player && bar.normal
                glyph:"music"; active:!!Hub.player?.isPlaying
                tip:Hub.music.privacy?"Música":Hub.player?.trackTitle || "Música"
                onClicked:bar.show("music")
                onAlternate:if(Hub.player?.canTogglePlaying)Hub.player.togglePlaying()
            }
            Row {
                id:tray
                visible:!bar.mini
                height:parent.height
                readonly property int limit:bar.wide?9:bar.normal?5:3
                spacing:2
                Repeater {
                    model:SystemTray.items
                    delegate: Rectangle {
                        id:trayIcon
                        required property var modelData
                        required property int index
                        visible:index<tray.limit
                        anchors.verticalCenter:parent.verticalCenter
                        height:30; width:28; radius:9
                        color:trayMouse.containsMouse?Hub.soft:"transparent"
                        Image {
                            anchors.centerIn:parent
                            width:18; height:18; sourceSize:Qt.size(22,22)
                            source:trayIcon.modelData.icon
                            fillMode:Image.PreserveAspectFit
                            asynchronous:true
                        }
                        Accessible.role:Accessible.Button
                        Accessible.name:trayMouse.tip
                        Accessible.onPressAction:trayMouse.activate(Qt.LeftButton)
                        HintArea {
                            id:trayMouse
                            tip:trayIcon.modelData.tooltipTitle || trayIcon.modelData.title || trayIcon.modelData.id
                            acceptedButtons:Qt.AllButtons
                            onClicked: ev=>activate(ev.button)
                            function activate(button) {
                                const t=trayIcon.modelData
                                if(button===Qt.MiddleButton) t.secondaryActivate()
                                else if((t.onlyMenu || button===Qt.RightButton) && t.hasMenu) {
                                    const at=trayIcon.mapToItem(bar.contentItem,0,trayIcon.height)
                                    t.display(bar,Math.round(at.x),Math.round(at.y+6))
                                } else t.activate()
                            }
                            onWheel: ev=>trayIcon.modelData.scroll(ev.angleDelta.y,false)
                        }
                    }
                }
            }
            Split {visible:tray.visible && tray.width>0}
            ItemButton {
                visible: !bar.mini && Hub.options.awake
                glyph:"coffee";fg:Hub.gold
                tip:"Siempre activo · Pulsar para reanudar los tiempos de reposo"
                onClicked:Hub.option("awake")
            }
            ItemButton {
                visible:bar.normal
                glyph:Hub.wifi?"wifi":Hub.ethernet?"ethernet":"offline"
                tip:Hub.networkName
                onClicked:bar.show("network")
            }
            ItemButton {
                visible:bar.normal && !!Hub.blue
                glyph:"bt";fg:Hub.blue?.enabled?Hub.gold:Hub.muted
                tip:"Bluetooth · "+Hub.blueStatus
                Rectangle {
                    visible:Hub.blueCount>0
                    width:8;height:8;radius:4;color:"#85e4b0"
                    border.color:Hub.ink;border.width:1
                    x:Math.round(parent.width/2+5);y:Math.round(parent.height/2+3)
                }
                onClicked:bar.show("bluetooth")
            }
            ItemButton {
                visible:!bar.mini
                glyph:Hub.sink?.audio?.muted||!Hub.sink?"mute":"volume"
                text:bar.wide && !!Hub.sink?Hub.volume+"%":""
                pad:8;tip:"Sonido · Clic derecho para silenciar"
                onClicked:bar.show("volume")
                onAlternate:Hub.run(["volume","mute-toggle"])
                onScrolled: amount=>Hub.run(["volume",amount>0?"raise":"lower"])
            }
            ItemButton {
                visible:Hub.hasBattery
                glyph:Hub.charging?"battery-charging":"battery"
                icon:Hub.charging?33:22
                batteryLevel:Hub.charge
                text:bar.mini?"":Hub.charge+"%"
                pad:8;fg:Hub.charge<=15?"#ff7085":Hub.gold
                tip:(Hub.charging?"Cargando":"Batería")+" · "+Hub.charge+"% · Centro de energía"
                onClicked:bar.show("energy")
                onAlternate:bar.show("system")
            }
            Split {visible:!bar.mini}
            ItemButton {
                glyph:Hub.quiet?"moon":"bell"
                onClicked:bar.show("notifications")
                onAlternate:Hub.option("dnd")
                tip:Hub.isRecording && Hub.options.privacy?"Avisos ocultos mientras grabas":"Notificaciones · Clic derecho para No molestar"
                Rectangle {visible:Hub.notices.length>0;width:8;height:8;x:22;y:5;radius:4;color:Hub.red;border.color:Hub.gold}
            }
            ItemButton {
                glyph:"sliders";active:Hub.page==="system";tip:"Centro de control"
                onClicked:bar.show("system")
                onAlternate:bar.show("settings")
            }
            ItemButton {
                glyph:"power";tip:"Sesión y energía";fg:Hub.gold
                onClicked:bar.show("power")
            }
        }
    }
}
