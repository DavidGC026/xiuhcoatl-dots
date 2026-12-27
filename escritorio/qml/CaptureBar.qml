// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

Item {
    id:bar
    required property var view
    width: 744; height:144
    property bool audioList:false
    property Item hoverItem:null
    property string help:""
    readonly property bool video:view.video
    readonly property color ink:"#1b0d0c"
    readonly property color gold:"#ffda88"
    readonly property color light:"#fff2df"
    readonly property color accent:view.accent
    readonly property string hint:{
        if (help!=="") return help
        if (actionState.recording) return "Hay una grabación en curso"
        if (video && view.valid && actionState.standalone)
            return "Para detener el video, vuelve a abrir Capturas DVG"
        const monitor=view.mode==="screen" ? displayInfo.name+"   ·   "+view.dimensions+" px" : ""
        if (video && view.valid)
            return (monitor ? monitor+"    |    " : "")+"Detener y guardar  ·  Impr Pant"
        if (monitor) return monitor
        if (view.mode==="window") {
            if (!view.windows.length) return "No hay ventanas visibles en este escritorio"
            if (view.windowError) return "No se pudo leer la ventana. Elige otra o usa Recorte"
            return view.selectedWindow<0 && view.windows.length>1 ? "Elige una ventana con un clic o con Tab" : ""
        }
        return view.valid ? "" : "Arrastra para seleccionar una zona"
    }
    // Put keyboard hints outside the toolbar so they cannot cover another
    // control, including while the bar is moved to the top of the screen.
    function hover(item,inside) {
        if (!inside && hoverItem!==item) return
        hoverItem=inside ? item : null
        help=""
        if (inside) helpDelay.restart()
        else helpDelay.stop()
    }
    Timer {
        id:helpDelay
        interval:520
        onTriggered:if (bar.hoverItem && bar.hoverItem.visible) bar.help=bar.hoverItem.tip
    }
    function setVideo(value) {
        if (actionState.recording && value) return
        audioList=false
        actionState.video=value
    }
    component Button: Rectangle {
        id:btn
        property string title:""
        property string glyph:""
        property string tip:""
        property bool selected:false
        property bool filled:false
        property bool framed:false
        property bool emphatic:false
        property bool round:false
        property color highlight:bar.gold
        property color ink:filled && enabled ? (bar.video ? "#fff8ef" : bar.ink) :
                           selected || click.containsMouse ? highlight : bar.light
        property int iconSize:21
        property int textSize:16
        signal tapped()
        height:46
        radius:round ? height/2 : 13
        opacity: enabled ? 1 : .58
        color: {
            if(filled) {
                if(!enabled) return "#38282a"
                const bg=bar.video?"#c41a3b":bar.gold
                return click.pressed?Qt.darker(bg,1.13):click.containsMouse?Qt.lighter(bg,1.08):bg
            }
            if(selected) return click.pressed?"#78262f":bar.video?"#541723":"#462022"
            if(click.pressed) return "#51262c"
            return click.containsMouse?"#352326":framed?"#221619":"transparent"
        }
        border.width: selected || framed || (filled && !enabled) ? 1 : 0
        border.color:selected?highlight:"#493035"
        Accessible.role:Accessible.Button
        Accessible.name:title || tip
        Accessible.checkable:selected
        Accessible.checked:selected
        Accessible.onPressAction:if (enabled) tapped()
        Behavior on color { ColorAnimation {duration:95} }
        Row {
            anchors.centerIn:parent; spacing:9
            Glyph {
                visible:btn.glyph!==""
                name:btn.glyph; width:btn.iconSize; ink:btn.ink; weight:1.85
                anchors.verticalCenter:parent.verticalCenter
            }
            Caption {
                visible:btn.title!==""
                text:btn.title; font.pixelSize:btn.textSize; font.weight:btn.selected || btn.filled || btn.emphatic?Font.DemiBold:Font.Medium
                color:btn.ink; anchors.verticalCenter:parent.verticalCenter
            }
        }
        MouseArea {
            id:click;anchors.fill:parent;hoverEnabled:true
            cursorShape:btn.enabled?Qt.PointingHandCursor:Qt.ArrowCursor
            onContainsMouseChanged:bar.hover(btn,containsMouse)
            onClicked:{bar.hover(btn,false);btn.tapped()}
        }
    }
    Rectangle {
        visible: bar.hint!=="" && !bar.audioList
        width:instruction.implicitWidth+40;height:38; radius:19
        anchors.horizontalCenter:parent.horizontalCenter
        y:bar.view.upper?bar.height+12:-height-12
        color:"#f0140b0f";border.color:"#8c633e"
        Caption {id:instruction; anchors.centerIn:parent; text:bar.hint; color:bar.light; font.pixelSize:15 }
    }
    Repeater {
        model:5
        Rectangle {
            required property int index
            anchors.fill:parent; anchors.margins:-2-index*3
            anchors.topMargin:3-index*3
            color:"#19040003"; radius:26+index*3
        }
    }
    Rectangle {
        anchors.fill:parent; radius:25
        border.color:"#ba884e"
        gradient:Gradient {
            GradientStop {position:0;color:"#231216"}
            GradientStop {position:1;color:"#10090e"}
        }
        Rectangle {anchors.fill:parent;anchors.margins:4;radius:21;color:"transparent";border.color:"#402a22"}
        MouseArea {anchors.fill:parent;acceptedButtons:Qt.AllButtons;onClicked:bar.audioList=false}
    }
    Row {
        id:brand
        x:24;y:25;spacing:10;height:30
        Mark {width:26;anchors.verticalCenter:parent.verticalCenter}
        Caption {text:"XIUHCÓATL";font.family:techFont;font.pixelSize:13;font.letterSpacing:1.3; color:bar.gold;anchors.verticalCenter:parent.verticalCenter}
    }
    MouseArea {
        id:moveBar
        readonly property string tip:"Mover la barra  ·  Espacio"
        anchors.fill:brand
        hoverEnabled:true
        cursorShape:Qt.PointingHandCursor
        onClicked:bar.view.shiftBar()
        onContainsMouseChanged:bar.hover(moveBar,containsMouse)
    }
    Rectangle {
        id:pair
        anchors.horizontalCenter:parent.horizontalCenter; y:15
        width:294;height:49;radius:25
        color:"#10080b";border.color:"#4b2f2b"
        Rectangle {
            x:bar.video?139:4; y:4; width:bar.video?151:135; height:41; radius:22
            color:bar.video?"#bd1839":bar.gold
            Behavior on x {NumberAnimation {duration:125;easing.type:Easing.OutCubic}}
            Behavior on width {NumberAnimation {duration:125;easing.type:Easing.OutCubic}}
        }
        Button {
            x:4;y:2;width:135;height:45
            title:"Captura";glyph:"camera";tip:"Captura  ·  C"
            color:"transparent";ink:bar.video?bar.light:bar.ink;emphatic:true
            onTapped:bar.setVideo(false)
        }
        Button {
            x:139;y:2;width:151;height:45
            title:"Grabación";glyph:"film";tip:"Grabación  ·  G";enabled:!actionState.recording
            color:"transparent";ink:bar.light;emphatic:true
            onTapped:bar.setVideo(true)
        }
    }
    Button {
        visible: !bar.video
        x:535;y:17;width:115; height:44
        glyph: actionState.edit?"check":"pencil"
        title:"Editar";tip:"Abrir en Satty después de capturar  ·  E";selected:actionState.edit
        onTapped:actionState.edit=!actionState.edit
    }
    Button {
        visible:bar.video
        x:525;y:17;width:136;height:44;iconSize:19;textSize:15
        title:actionState.audio==="both"?"Ambos":actionState.audio==="mic"?"Micrófono":actionState.audio==="system"?"Sistema":"Sin audio"
        glyph:actionState.audio==="both"?"voice":actionState.audio==="mic"?"mic":actionState.audio==="system"?"volume":"mute"
        selected:actionState.audio!=="off" || bar.audioList
        tip:"Elegir audio";onTapped:bar.audioList=!bar.audioList
    }
    Rectangle { x:669;y:25;width:1;height:28;color:"#58362e" }
    Button {
        x:679;y:16;width:48;glyph:"close";iconSize:23
        tip:"Cerrar  ·  Esc";onTapped:session.cancel()
    }
    Rectangle {
        x:24; y:73;width:parent.width-48;height:1;color:"#593628"
    }
    Row {
        y:85;x:20;spacing:8
        Button {
            title:"Recorte";width:146;glyph:"crop";tip:"Seleccionar una zona  ·  R"
            selected:bar.view.mode==="region";highlight:bar.accent
            onTapped:{bar.audioList=false;bar.view.chooseMode("region")}
        }
        Button {
            title:"Pantalla completa";width:202;glyph:"monitor";tip:"Capturar este monitor  ·  P"
            selected:bar.view.mode==="screen";highlight:bar.accent
            onTapped:{bar.audioList=false;bar.view.chooseMode("screen")}
        }
        Button {
            title:"Ventana";width:146;glyph:"window";tip:"Elegir una ventana  ·  V"
            selected:bar.view.mode==="window";highlight:bar.accent
            onTapped:{bar.audioList=false;bar.view.chooseMode("window")}
        }
    }
    Rectangle { x:544;y:93;height:30;width:1;color:"#593628" }
    Button {
        id:commit
        x:560; y:84; width:164; height:48; radius:15
        enabled:bar.view.valid
        title:bar.video?"Grabar":actionState.edit?"Capturar y editar":"Capturar"
        glyph:bar.video?"record":actionState.edit?"":"shutter"; iconSize:22
        tip:bar.video?"Iniciar grabación  ·  Intro":"Confirmar captura  ·  Intro"
        filled:true
        onTapped:bar.view.confirm()
    }
    Rectangle {
        visible:bar.video && bar.audioList
        x:452;y:bar.view.upper?bar.height+9:-height-10
        width:236;height:200;radius:18;color:"#ff170d11";border.color:"#98683b"
        Column {
            x:7;y:8
            Repeater {
                model:[["off","mute","Sin audio"],["system","volume","Sistema"],["mic","mic","Micrófono"],["both","voice","Sistema + micrófono"]]
                delegate:Button {
                    required property var modelData
                    width:222
                    title:modelData[2];glyph:modelData[1];selected:actionState.audio===modelData[0]
                    onTapped:{actionState.audio=modelData[0];bar.audioList=false}
                }
            }
        }
    }
}
