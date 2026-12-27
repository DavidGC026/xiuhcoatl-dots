import QtQuick

Column {
    id:root
    spacing:11
    readonly property var info:Hub.report
    readonly property var pending:info.updates || []
    readonly property var packages:info.packages || []
    property bool catalog:false
    property string selected:""
    property int limit:8
    readonly property var rows:catalog?packages:pending
    readonly property string stamp:info.checkedAt?Hub.locale.toString(new Date(info.checkedAt),"d MMM · HH:mm"):""
    function choose(value) { catalog=value; selected=""; limit=8 }
    Rectangle {
        width:parent.width;height:93;radius:20
        color:Qt.alpha(Hub.gold,.062); border.color:Hub.line
        Glyph {x:16;anchors.verticalCenter:parent.verticalCenter;name:"updates";width:34;ink:Hub.gold}
        Column {
            x:65; anchors.verticalCenter:parent.verticalCenter; spacing:6; width:parent.width-x-14
            Caption {
                width:parent.width;font.pixelSize:20
                text:Hub.checking?"Buscando actualizaciones…":!root.stamp?"Versiones de DVG OS":
                     !root.pending.length?"Sistema al día":root.pending.length+(root.pending.length===1?" paquete pendiente":" paquetes pendientes")
            }
            Caption {width:parent.width;color:Hub.muted;font.pixelSize:14
                text:root.stamp?"Última consulta · "+root.stamp:"Consulta el repositorio sin instalar cambios"}
        }
    }
    Flow {
        width:parent.width;spacing:8
        Chip {text:"Buscar ahora";glyph:"restart";solid:true;enabled:!Hub.checking && root.info.available!==false;onClicked:Hub.check("check")}
        Chip {text:"DVG Software";glyph:"arrow";visible:!!root.info.gui;onClicked:Hub.launch(["dvg-software","--actualizaciones"])}
    }
    Caption {
        width:parent.width;visible:!!text;text:root.info.warning || root.info.error || ""
        font.pixelSize:14;wrapMode:Text.Wrap;color:"#ffb984"
    }
    LineItem {
        title:"Consulta automática";detail:"Cada 6 horas mientras estés en línea"
        glyph:"clock";toggle:true;active:Hub.options.autoUpdates
        onClicked:Hub.options.autoUpdates=!active
    }
    Row {
        visible:root.packages.length+root.pending.length>0;spacing:8
        Chip {text:"Pendientes";active:!root.catalog;onClicked:root.choose(false)}
        Chip {text:"Novedades DVG";active:root.catalog;onClicked:root.choose(true)}
    }
    Repeater {
        model:root.rows.slice(0,root.limit)
        delegate:Column {
            id:release
            required property var modelData
            width:root.width;spacing:6
            readonly property bool open:root.selected===modelData.name
            LineItem {
                title:release.modelData.name
                detail:release.modelData.installed===release.modelData.available?"Instalado · "+release.modelData.available:
                       release.modelData.installed+"  →  "+release.modelData.available
                glyph:release.open?"down":"forward";active:release.open;showEnd:false
                onClicked:root.selected=release.open?"":release.modelData.name
            }
            Caption {
                x:12;width:parent.width-24;visible:release.open
                font.pixelSize:15; wrapMode:Text.Wrap;lineHeight:1.16;color:Hub.muted
                text:release.open?(release.modelData.notes || "Sin notas publicadas para esta versión."):""
            }
        }
    }
    Chip {visible:root.rows.length>root.limit;glyph:"down";text:"Ver más";onClicked:root.limit+=12}
}
