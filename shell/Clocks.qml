import QtQuick

Column {
    spacing:10
    Herald {width:166;anchors.horizontalCenter:parent.horizontalCenter; visible:Hub.options.clockStyle==="heraldico"}
    Caption {
        visible:Hub.options.clockStyle==="digital"; anchors.horizontalCenter:parent.horizontalCenter
        text:Hub.fmt(Hub.options.seconds?"HH:mm:ss":"HH:mm");height:86; font.family:Hub.tech;font.pixelSize:37;color:Hub.gold
    }
    Repeater {
        model:[["Heráldico","heraldico"],["Digital","digital"],["Ocultar en el escritorio","off"]]
        delegate:LineItem {
            required property var modelData
            glyph:"clock";title:modelData[0];active:Hub.options.clockStyle===modelData[1]
            onClicked:Hub.options.clockStyle=modelData[1]
        }
    }
    LineItem {glyph:"more";title:"Mostrar segundos";active:Hub.options.seconds;toggle:true;onClicked:Hub.options.seconds=!active}
}
