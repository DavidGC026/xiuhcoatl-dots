import QtQuick
import Quickshell.Bluetooth
import Quickshell.Networking

Column {
    id:radio
    property bool bluetooth:Hub.page==="bluetooth"
    readonly property var paired:Hub.blue?.devices?.values.filter(d=>d.paired||d.connected) || []
    spacing:9
    LineItem {
        visible:!radio.bluetooth
        glyph:Hub.wifi?"wifi":Hub.online?"ethernet":"offline"
        title:Hub.networkName
        detail:Hub.online?"Conexión activa":"No hay una conexión activa"
        active:Hub.online; showEnd:false
        onClicked:Hub.act(["panel-action","nmtui"])
    }
    LineItem {
        visible:!radio.bluetooth
        glyph:"wifi"; title:"Conectarse a una red";detail:"Elegir una red con NetworkManager"
        onClicked:Hub.act(["panel-action","nmtui"])
    }
    LineItem {
        visible:!radio.bluetooth
        glyph:"sliders";title:"Editar conexiones"
        onClicked:Hub.launch(["kcmshell6","kcm_networkmanagement"])
    }
    Caption {
        visible:!radio.bluetooth;width:parent.width; color:Hub.muted; font.pixelSize:14; wrapMode:Text.WordWrap
        text:"Si usas VNC, cambiar de red puede interrumpir el acceso remoto."
    }
    LineItem {
        visible:radio.bluetooth;glyph:"bt";title:"Bluetooth"
        detail:Hub.blue?.enabled?"Activo":Hub.blue?"Apagado":"Sin adaptador"
        toggle:true; active:!!Hub.blue?.enabled; enabled:!!Hub.blue
        onClicked:if(Hub.blue)Hub.blue.enabled=!Hub.blue.enabled
    }
    Repeater {
        model:radio.bluetooth && !!Hub.blue?.enabled?radio.paired:[]
        LineItem {
            required property var modelData
            glyph:"bt"; title:modelData.name || modelData.deviceName
            detail:modelData.connected?"Conectado · Pulsar para desconectar":"Pulsar para conectar"
            active:modelData.connected
            onClicked:if(modelData.connected)modelData.disconnect();else modelData.connect()
        }
    }
    LineItem {
        visible:radio.bluetooth
        glyph:"plus";title:"Gestionar dispositivos"
        onClicked:Hub.launch(["kcmshell6","kcm_bluetooth"])
    }
}
