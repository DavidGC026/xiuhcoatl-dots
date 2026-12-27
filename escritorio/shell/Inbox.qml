import QtQuick

Column {
    spacing:9
    LineItem {
        glyph:"moon";title:Hub.isRecording&&Hub.options.privacy?"Silencio al grabar":"No molestar";active:Hub.quiet;toggle:true
        onClicked:if(Hub.isRecording && Hub.options.privacy) Hub.sub("recorder");else Hub.option("dnd")
    }
    Caption {
        visible:!Hub.notices.length; width:parent.width;height:85; horizontalAlignment:Text.AlignHCenter
        text:"Sin notificaciones pendientes"; color:Hub.muted
    }
    Chip {
        glyph:"trash";text:"Descartar todas";visible:Hub.notices.length>0
        anchors.right:parent.right; onClicked:Hub.zap()
    }
    Repeater {
        model:Hub.notices.slice().reverse()
        delegate:Notice {required property var modelData;notice:modelData}
    }
}
