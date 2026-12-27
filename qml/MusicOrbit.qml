// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Dvg.Orbita

Item {
    id:root
    required property MusicLink player
    required property color gold
    required property color deep
    required property real u
    required property string assistant
    signal openAssistant()
    readonly property alias dialRegion:disc
    readonly property alias controlsRegion:consolePanel
    readonly property var track:player.track
    readonly property real duration:track.duration || 0
    readonly property bool playing:!!track.playing
    readonly property bool seeking:surface.seeking || scrub.pressed
    readonly property real progress:duration<=0 ? -1 : surface.seeking ? surface.preview :
        scrub.pressed ? scrub.preview : Math.min(1,player.position/duration)
    function stamp(seconds) {
        const n=Math.max(0,Math.floor(seconds))
        const pad=k=>String(k).padStart(2,"0")
        return (n>=3600 ? Math.floor(n/3600)+":"+pad(Math.floor(n/60)%60) : Math.floor(n/60))+":"+pad(n%60)
    }

    Item {
        id:disc
        z:1
        anchors.horizontalCenter:parent.horizontalCenter
        width:308*root.u;height:width
        Orb {
            anchors.fill:parent
            u:root.u;gold:root.gold;deep:root.deep
            interactive:false
            activity:""
            running:dial.running && !dial.hasCover
            fps:dial.fps
            Accessible.ignored:true
        }
        MusicDial {
            id:dial
            anchors.fill:parent
            source:({key:root.track.key || "",art:root.track.art || ""})
            progress:root.progress
            light:root.gold;accent:root.deep
            peak:root.player.peak
            running:root.visible && root.player.motion && root.playing
            fps:deck.meters.plugged?20:12
        }
        Rectangle {
            anchors.centerIn:parent
            width:root.seeking?128*root.u:62*root.u;height:62*root.u
            radius:height/2;color:"#dc100c17"
            border.color:Qt.alpha(root.gold,.62)
            opacity:root.seeking || (surface.overCenter && root.track.canToggle) ? 1 : 0
            Behavior on opacity {NumberAnimation {duration:120}}
            Glyph {
                visible:!root.seeking;name:root.playing?"pause":"play";solid:true
                width:29*root.u;ink:root.gold;anchors.centerIn:parent
            }
            Caption {
                visible:root.seeking
                anchors.centerIn:parent
                font.pixelSize:21*root.u
                text:root.stamp(root.progress*root.duration)
                color:root.gold
            }
        }
        MouseArea {
            id:surface
            anchors.fill:parent
            hoverEnabled:true
            acceptedButtons:Qt.LeftButton|Qt.RightButton
            property bool seeking:false
            property real preview:0
            property string heldKey:""
            readonly property real distance:Math.hypot(mouseX-width/2,mouseY-height/2)/width
            readonly property bool overCenterArea:distance<.316
            readonly property bool overCenter:containsMouse && overCenterArea && hintTimeout.running
            Timer {id:hintTimeout;interval:1850}
            onEntered:hintTimeout.restart()
            readonly property bool overRim:distance>=.316 && distance<=.496
            cursorShape:seeking?Qt.ClosedHandCursor:overRim && root.track.seek?Qt.OpenHandCursor:Qt.PointingHandCursor
            function follow(e) {
                const a=Math.atan2(e.x-width/2,height/2-e.y)/(2*Math.PI)
                const fraction=a<0?a+1:a
                // Clamp at twelve o’clock during a drag across the seam.
                if(seeking && preview>.85 && fraction<.15)preview=1
                else if(seeking && preview<.15 && fraction>.85)preview=0
                else preview=fraction
            }
            onPressed:e=>{
                heldKey=root.track.key || ""
                if(e.button===Qt.LeftButton && root.track.seek && overRim) {
                    follow(e)
                    seeking=true
                }
            }
            onPositionChanged:e=>{
                if(seeking && distance>.12)follow(e)
                else hintTimeout.restart()
            }
            onReleased:e=>{
                if(heldKey===root.track.key && containsMouse) {
                    if(seeking)root.player.control("seek",preview)
                    else if(e.button===Qt.RightButton || !root.track.canToggle || !overCenterArea)root.player.control("panel")
                    else root.player.control("toggle")
                }
                seeking=false
            }
            onCanceled:seeking=false
        }
    }

    // The top corner stays outside the dial. Pausing the video does not
    // pause playback or change the size and position of the controls.
    Rectangle {
        id:captureBadge
        objectName:"musicCapture"
        readonly property bool paused:root.track.capture==="paused"
        visible:paused || root.track.capture==="recording"
        anchors.right:parent.right;anchors.rightMargin:9*root.u
        y:12*root.u;width:82*root.u;height:29*root.u;radius:height/2
        color:paused?"#f524170d":"#f51e0910"
        border.color:paused?"#e8ad57":"#ef4362"
        Accessible.role:Accessible.StaticText
        Accessible.name:paused?"Grabación en pausa":"Grabando pantalla"
        Row {
            anchors.centerIn:parent;spacing:7*root.u
            Rectangle {
                anchors.verticalCenter:parent.verticalCenter
                width:9*root.u;height:width;radius:width/2
                color:"#ff4260";visible:!captureBadge.paused
            }
            Glyph {
                anchors.verticalCenter:parent.verticalCenter
                name:"pause";solid:true;width:13*root.u
                visible:captureBadge.paused;ink:"#ffcc76"
            }
            Caption {
                color:captureBadge.paused?"#ffda90":"#ffd7db"
                text:captureBadge.paused?"PAUSA":"REC"
                font.pixelSize:Math.max(9,13*root.u);font.weight:Font.DemiBold
                font.letterSpacing:root.u
            }
        }
    }
    Rectangle {
        id:consolePanel
        anchors.bottom:parent.bottom
        width:parent.width;height:161*root.u
        radius:26*root.u
        border.color:Qt.alpha(root.gold,.49)
        gradient:Gradient {
            GradientStop {position:0;color:Qt.tint("#fa150e16",Qt.alpha(root.deep,.13))}
            GradientStop {position:1;color:"#f40f0b12"}
        }
        Repeater {
            model:2
            Rectangle {
                required property int index
                x:(index?parent.width-23*root.u:23*root.u)-width/2
                y:28*root.u-width/2
                width:6*root.u;height:width;rotation:45
                color:root.gold
            }
        }
        Caption {
            anchors.horizontalCenter:parent.horizontalCenter
            horizontalAlignment:Text.AlignHCenter
            y:12*root.u;height:30*root.u;width:parent.width-74*root.u
            font.pixelSize:22*root.u;font.weight:Font.DemiBold
            text:root.track.title || ""
        }
        Caption {
            anchors.horizontalCenter:parent.horizontalCenter
            horizontalAlignment:Text.AlignHCenter
            y:42*root.u;height:22*root.u;width:parent.width-40*root.u
            font.pixelSize:Math.max(11,16*root.u);color:Qt.lighter(root.gold,1.12)
            text:root.track.artist || ""
        }
        Item {
            x:16*root.u;y:66*root.u;width:parent.width-32*root.u;height:26*root.u
            visible:root.duration>0
            readonly property real gutter:root.duration>=3600?Math.max(48,72*root.u):Math.max(35,52*root.u)
            Caption {
                width:parent.gutter;height:parent.height
                text:root.stamp(root.progress*root.duration);font.pixelSize:Math.max(10,14*root.u)
                horizontalAlignment:Text.AlignHCenter
            }
            Caption {
                anchors.right:parent.right
                width:parent.gutter;height:parent.height
                text:root.stamp(root.duration);font.pixelSize:Math.max(10,14*root.u)
                horizontalAlignment:Text.AlignHCenter;color:"#c6bab7"
            }
            MouseArea {
                id:scrub
                anchors.centerIn:parent
                width:parent.width-2*parent.gutter-14*root.u;height:parent.height
                enabled:!!root.track.seek && root.duration>0
                hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                property string heldKey:""
                readonly property real preview:Math.max(0,Math.min(1,mouseX/width))
                onPressed:heldKey=root.track.key || ""
                onReleased:if(heldKey===root.track.key)root.player.control("seek",preview)
                Rectangle {
                    anchors.verticalCenter:parent.verticalCenter
                    width:parent.width;height:Math.max(2,4*root.u);radius:height/2
                    color:Qt.alpha(root.gold,.17)
                    Rectangle {
                        width:parent.width*Math.max(0,root.progress);height:parent.height;radius:parent.radius
                        gradient:Gradient {
                            orientation:Gradient.Horizontal
                            GradientStop {position:0;color:root.deep}
                            GradientStop {position:1;color:root.gold}
                        }
                    }
                    Rectangle {
                        x:parent.width*root.progress-width/2
                        anchors.verticalCenter:parent.verticalCenter
                        rotation:45;radius:1
                        width:(scrub.containsMouse || root.seeking ? 11:8)*root.u
                        height:width;color:root.gold
                        visible:scrub.enabled
                    }
                }
            }
        }
        Caption {
            visible:root.duration<=0
            anchors.horizontalCenter:parent.horizontalCenter
            y:66*root.u;height:26*root.u
            text:root.playing?"En reproducción":"En pausa"
            color:"#d7cacc";font.pixelSize:Math.max(10,14*root.u)
        }
        component Button: Pill {
            u:root.u;gold:root.gold
            anchors.verticalCenter:parent.verticalCenter
            height:42*u
        }
        Item {
            width:parent.width;height:54*root.u;y:94*root.u
            Button {
                objectName:"musicAssistant"
                x:22*root.u
                glyph:deck.target.key?"voice":"sliders"
                hint:root.assistant
                onTriggered:root.openAssistant()
            }
            Row {
                height:parent.height;spacing:19*root.u
                anchors.horizontalCenter:parent.horizontalCenter
                Button {
                    objectName:"musicPrevious"
                    hint:"Anterior";glyph:"previous";flat:true;filledIcon:true
                    enabled:!!root.track.previous
                    onTriggered:root.player.control("previous")
                }
                Button {
                    objectName:"musicToggle"
                    height:50*root.u
                    hint:root.playing?"Pausar":"Reproducir";glyph:root.playing?"pause":"play"
                    selected:true;filledIcon:true
                    enabled:!!root.track.canToggle
                    onTriggered:root.player.control("toggle")
                }
                Button {
                    objectName:"musicNext"
                    hint:"Siguiente";glyph:"next";flat:true;filledIcon:true
                    enabled:!!root.track.next
                    onTriggered:root.player.control("next")
                }
            }
            Button {
                objectName:"musicPanel"
                anchors.right:parent.right;anchors.rightMargin:22*root.u
                glyph:"music";hint:"Abrir música"
                onTriggered:root.player.control("panel")
            }
        }
    }
}
