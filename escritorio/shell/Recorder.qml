import QtQuick

Column {
    id:root
    spacing:12
    readonly property string source:({both:"Sistema y micrófono",mic:"Micrófono",system:"Sistema",off:"Sin audio"})[Hub.capture.audio] || "Sin audio"
    readonly property string phase:({starting:"Preparando",recording:"Grabando",paused:"En pausa",pausing:"Pausando",saving:"Guardando"})[Hub.capture.phase] || ""
    Rectangle {
        visible:Hub.isRecording
        width:parent.width;height:137;radius:21
        color:Qt.alpha(Hub.paused?Hub.gold:"#ff5269",.076)
        border.color:Qt.alpha(Hub.paused?Hub.gold:"#ff5269",.32)
        Column {
            anchors.centerIn:parent;spacing:6
            Caption {text:root.phase.toUpperCase();color:Hub.paused?Hub.gold:"#ff859d";font.letterSpacing:2.5;font.pixelSize:13;anchors.horizontalCenter:parent.horizontalCenter}
            Caption {text:Hub.elapsed;font.family:Hub.tech;font.pixelSize:32;anchors.horizontalCenter:parent.horizontalCenter}
            Caption {text:root.source;color:Hub.muted;anchors.horizontalCenter:parent.horizontalCenter}
        }
    }
    Flow {
        width:parent.width;spacing:9;visible:Hub.isRecording
        Chip {
            text:Hub.paused?"Reanudar":"Pausar";glyph:Hub.paused?"play":"pause"
            enabled:Hub.canPause
            onClicked:Hub.act(["record",Hub.paused?"resume":"pause"])
        }
        Chip {
            text:"Detener y guardar";glyph:"stop";solid:true;destructive:true
            enabled:Hub.capture.phase!=="saving";onClicked:Hub.act(["record","stop"])
        }
    }
    LineItem {
        visible:!Hub.isRecording;glyph:"record";title:"Nueva grabación"
        detail:"Recorte, pantalla completa o ventana";active:true
        onClicked:Hub.act(["panel-action","record"])
    }
    Caption {
        width:parent.width-16;x:8;color:Hub.muted;wrapMode:Text.Wrap;lineHeight:1.17;font.pixelSize:15
        text:Hub.isRecording?"Usa Impr Pant para guardar el MP4, incluso durante una pausa.":
            "Elige Sistema, Micrófono o ambos en el selector. Cada grabación empieza sin audio hasta que elijas una fuente."
    }
    LineItem {
        title:"Privacidad al grabar";toggle:true;glyph:"shield";active:Hub.options.privacy
        detail:active?"Ocultar avisos hasta guardar el video":"Respetar el ajuste de No molestar"
        onClicked:Hub.options.privacy=!active
    }
    MusicRecording {}
    LineItem {
        glyph:"history";title:"Capturas y videos";detail:"Ver, editar o compartir";onClicked:Hub.sub("history")
    }
}
