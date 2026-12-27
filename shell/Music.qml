// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Services.Mpris

Column {
    id:music
    spacing:14
    readonly property var player:Hub.player
    readonly property var bridge:Hub.music
    readonly property var nativeApp:DesktopEntries.byId("subsonic-player")
    readonly property var androidApp:DesktopEntries.byId("com.dvguzman.disaylix") ||
        DesktopEntries.byId("waydroid.com.subsonic.player.rebirth")
    readonly property bool details:bridge.available && !bridge.privacy
    readonly property bool hasTime:bridge.available && bridge.canCount
    readonly property real duration:hasTime?player.length:0
    property real elapsed:0
    function refresh() {if(!step.pressed)elapsed=bridge.seconds()}
    onDurationChanged:Qt.callLater(refresh)
    onPlayerChanged:Qt.callLater(refresh)
    Component.onCompleted:refresh()
    Connections {
        target:music.player
        function onPositionChanged() { music.refresh() }
    }
    Timer {
        interval:500;repeat:true;running:music.hasTime && !!music.player?.isPlaying
        onTriggered:music.refresh()
    }
    Rectangle {
        width:164;height:164;radius:20;color:"#170e17";border.color:Hub.line
        anchors.horizontalCenter:parent.horizontalCenter
        Rectangle {
            anchors.centerIn:parent;width:136;height:width;radius:width/2
            visible:art.status!==Image.Ready
            color:Hub.soft;border.color:Hub.line
            Rectangle {
                anchors.centerIn:parent;width:112;height:width;radius:width/2
                color:Qt.alpha(Hub.red,.12);border.color:Hub.red
                Glyph {anchors.centerIn:parent;width:51;name:"music";ink:Hub.gold}
            }
        }
        Image {
            id:art
            width:144;height:144;anchors.centerIn:parent
            source:music.details?music.bridge.cover:""
            asynchronous:true;cache:false;clip:true
            // A new track can reuse the same temporary cover file.
            Connections {
                target:music.bridge
                function onTrackKeyChanged() {
                    art.source=""
                    art.source=Qt.binding(()=>music.details?music.bridge.cover:"")
                }
            }
            fillMode:Image.PreserveAspectCrop;sourceSize:Qt.size(360,360)
        }
    }
    Column {
        width:parent.width;spacing:5
        Caption {
            text:music.details?(music.player.trackTitle || music.player.identity):
                music.bridge.privacy?"Reproducción privada":"Sin reproducción"
            horizontalAlignment:Text.AlignHCenter;width:parent.width;font.pixelSize:22
            wrapMode:Text.Wrap;maximumLineCount:2;font.weight:Font.DemiBold
        }
        Caption {
            text:music.details?(music.player.trackArtist || music.player.identity):
                (music.player?.identity || "Abre un reproductor para controlar tu música.")
            horizontalAlignment:Text.AlignHCenter;width:parent.width;color:Hub.gold;font.pixelSize:16
        }
        Caption {
            visible:music.details && !!text
            text:music.player?.trackAlbum || ""
            horizontalAlignment:Text.AlignHCenter;width:parent.width;color:Hub.muted;font.pixelSize:14
        }
    }
    Item {
        width:parent.width;height:32;visible:music.hasTime
        readonly property int gutter:music.duration>=3600?70:46
        Caption {
            width:parent.gutter;height:parent.height
            text:music.bridge.timeText(step.pressed?step.position*music.duration:music.elapsed)
            font.pixelSize:14;horizontalAlignment:Text.AlignHCenter
        }
        QQC.Slider {
            id:step
            property string heldKey:""
            anchors.centerIn:parent
            width:parent.width-2*parent.gutter-12;height:32
            enabled:music.bridge.canSeek
            Accessible.name:"Posición de la pista"
            value:music.duration>0?music.elapsed/music.duration:0
            horizontalPadding:0
            onPressedChanged:{
                if(pressed)heldKey=music.bridge.trackKey
                else if(heldKey) {
                    music.bridge.seek(value,heldKey)
                    heldKey=""
                    music.refresh()
                }
            }
            onMoved:if(!pressed && !heldKey)music.bridge.seek(value,music.bridge.trackKey)
            background:Rectangle {
                x:step.leftPadding;y:(step.height-height)/2;width:step.availableWidth;height:5;radius:3
                color:Qt.alpha(Hub.gold,.15)
                Rectangle {
                    width:parent.width*step.visualPosition;height:parent.height;radius:parent.radius
                    gradient:Gradient {
                        orientation:Gradient.Horizontal
                        GradientStop {position:0;color:Hub.red}
                        GradientStop {position:1;color:Hub.gold}
                    }
                }
            }
            handle:Rectangle {
                visible:step.enabled
                x:step.leftPadding+step.visualPosition*(step.availableWidth-width)
                y:(step.height-height)/2
                width:step.pressed?15:11;height:width;rotation:45;radius:2;color:Hub.gold
            }
        }
        Caption {
            width:parent.gutter;height:parent.height;anchors.right:parent.right
            text:music.bridge.timeText(music.duration)
            font.pixelSize:14;color:Hub.muted;horizontalAlignment:Text.AlignHCenter
        }
    }
    Row {
        anchors.horizontalCenter:parent.horizontalCenter;spacing:music.width<340?7:14
        visible:!!music.player
        Chip {
            height:43;anchors.verticalCenter:parent.verticalCenter
            visible:!!music.player?.shuffleSupported;enabled:!!music.player?.canControl
            glyph:"shuffle";active:!!music.player?.shuffle
            tip:active?"Desactivar orden aleatorio":"Orden aleatorio"
            onClicked:music.player.shuffle=!music.player.shuffle
        }
        Chip {
            glyph:"previous";height:48;fill:true;tip:"Anterior"
            anchors.verticalCenter:parent.verticalCenter
            enabled:!!music.player?.canGoPrevious;onClicked:music.player.previous()
        }
        Chip {
            glyph:music.player?.isPlaying?"pause":"play";height:54;fill:true;solid:true
            tip:music.player?.isPlaying?"Pausar":"Reproducir"
            enabled:!!music.player?.canTogglePlaying
            onClicked:music.player.togglePlaying()
        }
        Chip {
            glyph:"next";height:48;fill:true;tip:"Siguiente"
            anchors.verticalCenter:parent.verticalCenter
            enabled:!!music.player?.canGoNext;onClicked:music.player.next()
        }
        Chip {
            height:43;anchors.verticalCenter:parent.verticalCenter
            visible:!!music.player?.loopSupported;enabled:!!music.player?.canControl
            readonly property int mode:music.player?.loopState ?? MprisLoopState.None
            glyph:mode===MprisLoopState.Track?"repeat-one":"repeat"
            active:mode!==MprisLoopState.None
            tip:mode===MprisLoopState.Track?"Desactivar repetición":active?"Repetir pista":"Repetir lista"
            onClicked:music.player.loopState=mode===MprisLoopState.None?MprisLoopState.Playlist:
                mode===MprisLoopState.Playlist?MprisLoopState.Track:MprisLoopState.None
        }
    }
    Tune {
        visible:!!music.player?.volumeSupported && !!music.player?.canControl
        property real remembered:.5
        readonly property real gain:music.player?.volume || 0
        onGainChanged:if(gain>0)remembered=Math.min(1,gain)
        value:Math.round(100*gain)
        muted:gain<=0;glyph:muted?"mute":"volume"
        title:"Volumen del reproductor"
        onClicked:music.player.volume=muted?remembered:0
        onMoved:level=>{if(visible && music.player?.volumeSupported)music.player.volume=level/100}
    }
    LineItem {
        glyph:"orb";title:"Música en Órbita";toggle:true;small:true
        active:Hub.options.orbMusic
        onClicked:Hub.options.orbMusic=!active
    }
    MusicRecording {small:true}
    LineItem {
        visible:Hub.players.length>1 || !!music.bridge.preferred
        glyph:"voice";title:"Elegir automáticamente";small:true
        active:!music.bridge.preferred
        onClicked:music.bridge.preferred=null
    }
    Repeater {
        model:Hub.players
        LineItem {
            required property var modelData
            glyph:"music";title:modelData.identity;active:modelData===music.player
            detail:Hub.players.length>1 && !music.bridge.privacy?(modelData.trackTitle || ""):""
            small:!detail.length
            onClicked:{
                if(Hub.players.length>1)music.bridge.preferred=modelData
                else if(modelData.canRaise) {Hub.close();modelData.raise()}
            }
            onAlternate:if(modelData.canRaise) {Hub.close();modelData.raise()}
        }
    }
    Flow {
        width:parent.width;spacing:8
        Repeater {
            model:[music.nativeApp,music.androidApp].filter(app=>!!app)
            Chip {
                required property var modelData
                text:"Abrir "+modelData.name;glyph:"music";solid:!music.player
                onClicked:{Hub.close();modelData.execute()}
            }
        }
        Chip {
            visible:!music.player && !music.nativeApp && !music.androidApp
            text:"Abrir aplicaciones";glyph:"grid";fill:true
            onClicked:Hub.act(["apps"])
        }
    }
}
