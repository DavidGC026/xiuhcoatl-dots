import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Column {
    id:music
    spacing:15
    property var preferred:null
    readonly property var disaylix: DesktopEntries.byId("com.dvguzman.disaylix")
                                    || DesktopEntries.byId("waydroid.com.subsonic.player.rebirth")
                                    || DesktopEntries.byId("subsonic-player")
    readonly property var player:preferred && Hub.players.includes(preferred)?preferred:Hub.player
    Rectangle {
        width:140;height:140;radius:32;color:"#2a111a";border.color:Hub.line
        anchors.horizontalCenter:parent.horizontalCenter
        Glyph {anchors.centerIn:parent;width:57;name:"music";visible:art.status!==Image.Ready}
        Image {
            id:art
            width:124;height:124;anchors.centerIn:parent
            source:music.player?.trackArtUrl?.toString().startsWith("file:")?music.player.trackArtUrl:""
            fillMode:Image.PreserveAspectFit;sourceSize:Qt.size(262,262)
        }
    }
    Column {
        width:parent.width;spacing:6
        Caption {
            text:music.player?.trackTitle || music.player?.identity || "Sin reproducción"
            horizontalAlignment:Text.AlignHCenter; width:parent.width;font.pixelSize:21
        }
        Caption {
            text:music.player?.trackArtist || music.player?.identity || "Los controles aparecerán al reproducir música."
            horizontalAlignment:Text.AlignHCenter;width:parent.width;color:Hub.muted;font.pixelSize:15
        }
    }
    Row {
        anchors.horizontalCenter:parent.horizontalCenter; spacing:18
        Chip {glyph:"previous";height:49;enabled:!!music.player?.canGoPrevious;onClicked:music.player.previous()}
        Chip {
            glyph:music.player?.isPlaying?"pause":"play";height:49;fill:true;solid:true
            enabled:!!music.player?.canTogglePlaying
            onClicked:music.player.togglePlaying()
        }
        Chip {glyph:"next";height:49;enabled:!!music.player?.canGoNext;onClicked:music.player.next()}
    }
    Repeater {
        model:Hub.players
        LineItem {
            required property var modelData
            glyph:"music"; title:modelData.identity;active:modelData===music.player;small:true
            onClicked:music.preferred=modelData
            onAlternate:if(modelData.canRaise) {Hub.close();modelData.raise()}
        }
    }
    Chip {
        visible:!!music.disaylix;text:"Abrir "+(music.disaylix?.name || "DISAYLIX");glyph:"music"
        anchors.horizontalCenter:parent.horizontalCenter;solid:true
        onClicked:{Hub.close();music.disaylix?.execute()}
    }
    Chip {
        visible:!music.player && !music.disaylix; text:"Abrir aplicaciones";glyph:"grid";fill:true
        anchors.horizontalCenter:parent.horizontalCenter
        onClicked:Hub.act(["apps"])
    }
}
