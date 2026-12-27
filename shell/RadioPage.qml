import QtQuick
import Quickshell.Bluetooth

Column {
    id:radio
    readonly property var paired:Hub.blue?.devices?.values.filter(d=>d.paired||d.connected) || []
    spacing:9
    LineItem {
        glyph:"bt";title:"Bluetooth"
        detail:Hub.blue?.enabled?"Activo":Hub.blue?"Apagado":"Sin adaptador"
        toggle:true; active:!!Hub.blue?.enabled; enabled:!!Hub.blue
        onClicked:if(Hub.blue)Hub.blue.enabled=!Hub.blue.enabled
    }
    Repeater {
        model:!!Hub.blue?.enabled?radio.paired:[]
        LineItem {
            required property var modelData
            glyph:"bt"; title:modelData.name || modelData.deviceName
            detail:modelData.connected?"Conectado · Pulsar para desconectar":"Pulsar para conectar"
            active:modelData.connected
            onClicked:if(modelData.connected)modelData.disconnect();else modelData.connect()
        }
    }
    LineItem {
        glyph:"plus";title:"Gestionar dispositivos"
        onClicked:Hub.launch(["kcmshell6","kcm_bluetooth"])
    }
}
