import QtQuick
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell

Column {
    id:control
    property int half:Math.floor((width-10)*.5)
    spacing:10
    Grid {
        columns:2;spacing:10;width:parent.width
        LineItem {
            width:control.half; glyph:Hub.wifi?"wifi":Hub.online?"ethernet":"offline"
            title:Hub.wifi?"Wi-Fi":"Red"; detail:Hub.networkName; showEnd:false; active:Hub.online
            onClicked:Hub.sub("network")
        }
        LineItem {
            width:control.half; glyph:"bt";title:"Bluetooth"
            detail:Hub.blue?.enabled?"Activo":Hub.blue?"Apagado":"Sin adaptador"
            active:!!Hub.blue?.enabled;showEnd:false
            onClicked:Hub.sub("bluetooth")
        }
        LineItem {
            width:control.half;glyph:"moon";title:"No molestar"
            active:Hub.quiet;showEnd:false;detail:Hub.isRecording&&Hub.options.privacy?"Durante el video":active?"Avisos en silencio":"Recibir avisos"
            onClicked:if(Hub.isRecording && Hub.options.privacy) Hub.sub("recorder"); else Hub.option("dnd")
        }
        LineItem {
            width:control.half; glyph:"coffee";title:"Siempre activo"
            active:Hub.options.awake;showEnd:false;detail:active?"Reposo en pausa":"Reposo automático"
            onClicked:Hub.option("awake")
        }
    }
    Rectangle {
        width:parent.width; height:sliders.implicitHeight+16
        radius:18;color:"#1a140e0f";border.color:"#3e2c24"
        Column {
            id:sliders;x:10;y:8;width:parent.width-22; spacing:5
            Tune {
                title:Hub.sink?.description || "Sin salida de audio"
                value:Hub.sink?Hub.volume:-1;muted:!!Hub.sink?.audio?.muted; glyph:muted||!Hub.sink?"mute":"volume"
                onClicked:Hub.sub("volume")
                onMoved: level=>Hub.run(["volume",String(level)])
            }
            Tune {
                visible:Hub.backlight>=0
                title:"Brillo";value:Hub.backlight; glyph:"sun"
                onClicked:Hub.run(["brightness","50"])
                onMoved:level=>Hub.run(["brightness",String(level)])
            }
        }
    }
    LineItem {
        title:Hub.player && !Hub.music.privacy?(Hub.player.trackTitle || Hub.player.identity):"Música"
        detail:(!Hub.music.privacy && Hub.player?.trackArtist) || (Hub.player?.isPlaying?"En reproducción":"Controles multimedia")
        glyph:"music"; onClicked:Hub.sub("music")
    }
    Row {
        spacing:10
        LineItem {width:control.half; glyph:"volume";title:"Sonido";small:true;onClicked:Hub.sub("volume")}
        LineItem {width:control.half; glyph:"clipboard";title:"Portapapeles";small:true;onClicked:Hub.sub("clipboard")}
    }
    Row {
        spacing:10
        LineItem {width:control.half; glyph:"grid";title:"Ventanas";small:true;onClicked:Hub.sub("windows")}
        LineItem {width:control.half; glyph:"sliders";title:"Ajustes";small:true;onClicked:Hub.sub("settings")}
    }
    Row {
        spacing:10
        LineItem {width:control.half;glyph:"history";title:"Capturas";small:true;onClicked:Hub.sub("history")}
        LineItem {width:control.half;glyph:"phone";title:"Teléfono";small:true;onClicked:Hub.sub("phone")}
    }
    LineItem {
        visible:Hub.isRecording;active:true;warning:!Hub.paused;glyph:Hub.paused?"pause":"record"
        title:(Hub.paused?"En pausa":"Grabando")+"   ·   "+Hub.elapsed
        detail:"Audio y privacidad de la grabación";onClicked:Hub.sub("recorder")
    }
    Row {
        id:tools
        width:parent.width;spacing:7
        component Tool:Chip {width:Math.floor((tools.width-35)/6);height:44}
        Tool {glyph:"camera";tip:"Captura y grabación · Impr Pant";onClicked:Hub.act(["panel-action","screenshot"]);onAlternate:Hub.act(["panel-action","screenshot","--full"])}
        Tool {glyph:Hub.isRecording?"stop":"record";tip:Hub.isRecording?"Detener grabación":"Elegir qué grabar";destructive:Hub.isRecording;active:Hub.isRecording;onClicked:Hub.act(Hub.isRecording?["record","stop"]:["panel-action","record"])}
        Tool {glyph:"drop";tip:"Copiar color";onClicked:Hub.act(["panel-action","color"])}
        Tool {glyph:"keyboard";tip:"Atajos";onClicked:Hub.sub("shortcuts")}
        Tool {glyph:"lock";tip:"Bloquear";onClicked:Hub.act(["lock"])}
        Tool {glyph:"power";tip:"Sesión y energía";onClicked:Hub.sub("power")}
    }
    Flow {
        id:trayList; width:parent.width;spacing:6
        visible:SystemTray.items.values.length>0
        Repeater {
            model:SystemTray.items
            delegate:Chip {
                required property var modelData
                width:38; height:38
                tip:modelData.tooltipTitle || modelData.title || modelData.id
                Image {source:parent.modelData.icon;sourceSize:Qt.size(24,24);width:21;height:21;anchors.centerIn:parent}
                onClicked:{
                    if(modelData.onlyMenu)alternate()
                    else{Hub.close();modelData.activate()}
                }
                onAlternate:{
                    const panel=QsWindow.window
                    const p=mapToItem(panel.contentItem,0,0)
                    if(modelData.hasMenu)modelData.display(panel,Math.round(p.x),Math.round(p.y))
                }
            }
        }
    }
    Flow {
        width:parent.width;spacing:7
        Chip {
            glyph:"bolt";text:Hub.hasBattery?Hub.charge+"%":"Energía"
            tip:"Centro de energía";onClicked:Hub.sub("energy")
        }
        Chip {glyph:"monitor";text:"Pantallas";onClicked:Hub.sub("displays")}
        Chip {
            glyph:"updates";text:Hub.updateCount?String(Hub.updateCount):"DVG OS"
            tip:"Actualizaciones";onClicked:Hub.sub("updates")
        }
    }
}
