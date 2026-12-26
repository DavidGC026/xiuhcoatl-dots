import QtQuick
import Quickshell.Services.Pipewire

Column {
    id:sound
    spacing:12
    Tune {
        title:Hub.sink?.description || "Sin salida de audio"
        value:Hub.sink?Hub.volume:-1; muted:!!Hub.sink?.audio?.muted;glyph:muted||!Hub.sink?"mute":"volume"
        onClicked:if(Hub.sink)Hub.run(["volume","mute-toggle"])
        onMoved:level=>Hub.run(["volume",String(level)])
    }
    Tune {
        visible:Hub.backlight>=0;title:"Brillo";value:Hub.backlight;glyph:"sun"
        onClicked:Hub.run(["brightness","50"])
        onMoved:level=>Hub.run(["brightness",String(level)])
    }
    LineItem {
        glyph:"voice"; title:"Silenciar micrófono"
        toggle:true; active:!!Hub.mic?.audio?.muted;detail:Hub.mic?.description || "Sin entrada de audio"
        enabled:!!Hub.mic
        onClicked:Hub.run(["volume","mic-toggle"])
    }
    Repeater {
        model:Hub.lab?[]:Pipewire.nodes.values.filter(n=>n.isSink && !n.isStream && !!n.audio)
        delegate:LineItem {
            required property var modelData
            glyph:"volume"; title:modelData.description || modelData.nickname || modelData.name
            active:Hub.sink===modelData; small:true
            onClicked:Pipewire.preferredDefaultAudioSink=modelData
        }
    }
    LineItem {
        glyph:"sliders"; title:"Mezclador de volumen"; detail:"Salida, entrada y volumen por aplicación"
        onClicked:Hub.act(["panel-action","pavucontrol"])
    }
}
