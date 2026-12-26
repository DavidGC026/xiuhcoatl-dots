import QtQuick

Column {
    id:power
    spacing:10
    property string pending:""
    LineItem {
        glyph:"lock"; title:"Bloquear ahora";detail:"Contraseña de la sesión";onClicked:Hub.act(["lock"])
    }
    Repeater {
        model:[
            ["moon","Suspender","suspend"],
            ["logout","Cerrar sesión","logout"],
            ["restart","Reiniciar","reboot"],
            ["power","Apagar","poweroff"]
        ]
        delegate:LineItem {
            required property var modelData
            readonly property bool asking:power.pending===modelData[2]
            glyph:modelData[0];title:modelData[1]
            active:asking
            warning:asking || modelData[2]==="poweroff"
            onClicked: {
                power.pending=modelData[2];confirm.text=modelData[1];dismiss.restart()
            }
        }
    }
    Caption {
        visible:power.pending!==""
        width:parent.width; horizontalAlignment:Text.AlignHCenter
        text:power.pending==="suspend"?"Se interrumpirá la conexión remota.":"Guarda el trabajo abierto antes de continuar."
        color:Hub.muted;font.pixelSize:14;wrapMode:Text.WordWrap
    }
    Row {
        spacing:10; anchors.horizontalCenter:parent.horizontalCenter
        Chip {text:"Cancelar";glyph:"close";onClicked:Hub.close()}
        Chip {
            id:confirm;visible:power.pending!=="";destructive:true;solid:true
            onClicked:if(power.pending)Hub.act(["power",power.pending])
        }
    }
    Timer {id:dismiss;interval:8000;onTriggered:power.pending=""}
}
