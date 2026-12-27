import QtQuick
import Quickshell

Column {
    id:page
    spacing:12
    property var screens:[]
    property string chosen:""
    readonly property var output:screens.find(m=>m.name===chosen)
    readonly property var others:screens.filter(m=>m.name!==chosen && !m.mirror)
    property string mode:""
    property real factor:1
    property string side:"keep"
    property string reference:""
    property bool expanded:false
    property string trial:""
    property string message:""
    property bool saved:false
    property double deadline:0
    property int seconds:0
    readonly property var scales:(output?.choices || []).find(v=>v.mode===mode)?.scales || []
    readonly property bool changed:mode!==output?.mode || Math.abs(factor-(output?.scale||1))>.0001 || side!=="keep"
    function choose(m) {
        chosen=m.name
        mode=m.mode
        factor=m.scale
        reference=m.mirror || others[0]?.name || ""
        side="keep"
        expanded=false
    }
    function refresh() { req.send(["displays","status"]) }
    function format(mode) {return mode.replace("x"," × ").replace("@","   ·   ")+" Hz"}
    function apply() {
        if (!output || req.busy || trial) return
        message=""
        req.send(["displays","try",chosen,mode,String(factor),side,reference])
    }
    Request {
        id:req
        onDone: data=>{
            if(data.error){page.message=data.error;return}
            page.screens=data.screens || []
            page.saved=!!data.saved
            page.trial=data.token || ""
            page.deadline=Date.now()+data.remaining*1000
            page.seconds=Math.ceil(data.remaining)
            if(page.screens.length)page.choose(page.output || page.screens[0])
        }
    }
    Component.onCompleted:refresh()
    Connections {
        target:Quickshell
        function onScreensChanged(){rescan.restart()}
    }
    Timer {id:rescan;interval:1700;onTriggered:page.refresh()}
    Timer {
        interval:300;repeat:true;running:page.trial!==""
        onTriggered:{
            page.seconds=Math.max(0,Math.ceil((page.deadline-Date.now())/1000))
            if(!page.seconds && !req.busy)page.refresh()
        }
    }
    Row {
        width:parent.width;height:38
        Caption {
            width:parent.width-40;height:parent.height;color:Hub.muted
            text:req.busy?"Consultando pantallas…":page.screens.length===0?"No hay salidas disponibles":
                 page.screens.length+(page.screens.length===1?" pantalla":" pantallas")+(page.saved?"   ·   Distribución guardada":"")
        }
        Chip {glyph:"restart";tip:"Volver a detectar";enabled:!req.busy;onClicked:{page.message="";page.refresh()}}
    }
    Rectangle {
        visible:page.trial!=="";width:parent.width;height:130;radius:19
        color:Qt.alpha(Hub.gold,.08);border.color:Hub.line
        Column {
            anchors.centerIn:parent;width:parent.width-18;spacing:10
            Caption {text:"¿Conservar los cambios?";anchors.horizontalCenter:parent.horizontalCenter;font.pixelSize:19}
            Caption {
                text:"Se volverá al ajuste anterior en "+page.seconds+" s"
                color:Hub.gold;font.pixelSize:14;anchors.horizontalCenter:parent.horizontalCenter
            }
            Row {
                spacing:9;anchors.horizontalCenter:parent.horizontalCenter
                Chip {text:"Revertir";enabled:!req.busy;onClicked:req.send(["displays","cancel",page.trial])}
                Chip {text:"Conservar";glyph:"check";solid:true;enabled:!req.busy && page.seconds>0;onClicked:req.send(["displays","confirm",page.trial])}
            }
        }
    }
    Caption {
        width:parent.width;visible:!!text;text:page.message;color:"#ff8896";font.pixelSize:15;wrapMode:Text.Wrap
    }
    Rectangle {
        id:canvas
        width:parent.width;height:174;radius:18;color:"#60070008";border.color:Hub.line
        property var layout:page.screens.filter(m=>!m.mirror).map(m=>{
            const wh=m.mode.split("@")[0].split("x")
            return {name:m.name,x:m.x,y:m.y,w:Number(wh[m.transform%2])/m.scale,h:Number(wh[1-m.transform%2])/m.scale}
        })
        readonly property real minX:Math.min(...layout.map(m=>m.x),0)
        readonly property real minY:Math.min(...layout.map(m=>m.y),0)
        readonly property real w:Math.max(...layout.map(m=>m.x+m.w),1)-minX
        readonly property real h:Math.max(...layout.map(m=>m.y+m.h),1)-minY
        readonly property real k:Math.min((width-44)/w,(height-30)/h)
        Repeater {
            model:canvas.layout
            delegate:Rectangle {
                id:tile
                required property var modelData
                property bool selected:page.chosen===modelData.name || page.output?.mirror===modelData.name
                x:(canvas.width-canvas.w*canvas.k)/2+(modelData.x-canvas.minX)*canvas.k+3
                y:(canvas.height-canvas.h*canvas.k)/2+(modelData.y-canvas.minY)*canvas.k+3
                width:Math.max(5,modelData.w*canvas.k-6)
                height:Math.max(5,modelData.h*canvas.k-6)
                radius:12;color:Qt.alpha(Hub.gold,selected?.17:point.containsMouse?.095:.038)
                border.color:selected?Hub.gold:Hub.line;border.width:selected?2:1;clip:true
                Column {
                    anchors.centerIn:parent;spacing:6;width:parent.width
                    Glyph {width:25;visible:tile.height>60;name:"monitor";anchors.horizontalCenter:parent.horizontalCenter;ink:tile.selected?Hub.gold:Hub.muted}
                    Caption {
                        text:page.screens.filter(m=>m.name===tile.modelData.name || m.mirror===tile.modelData.name).map(m=>m.name).join(" + ")
                        font.pixelSize:14;width:parent.width-8;anchors.horizontalCenter:parent.horizontalCenter
                        horizontalAlignment:Text.AlignHCenter
                    }
                }
                MouseArea {
                    id:point;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                    enabled:!page.trial && !req.busy
                    onClicked:page.choose(page.screens.find(m=>m.name===tile.modelData.name))
                }
            }
        }
    }
    Column {
        width:parent.width;spacing:11;visible:!!page.output && !page.trial
        enabled:!req.busy
        Flow {
            spacing:8;width:parent.width
            Repeater {
                model:page.screens
                Chip {required property var modelData;text:modelData.name;tip:modelData.title
                    glyph:modelData.mirror?"link":"monitor";active:page.chosen===modelData.name
                    onClicked:{page.message="";page.choose(modelData)}}
            }
        }
        LineItem {
            title:"Resolución y frecuencia";glyph:page.expanded?"up":"down";showEnd:false
            detail:page.mode?page.format(page.mode):"";onClicked:page.expanded=!page.expanded
        }
        Flow {
            visible:page.expanded;width:parent.width;spacing:6
            Repeater {
                model:page.expanded?page.output?.choices || []:[]
                Chip {
                    required property var modelData;text:page.format(modelData.mode);size:14
                    active:page.mode===modelData.mode
                    onClicked:{
                        page.mode=modelData.mode
                        page.expanded=false
                        if(!modelData.scales.includes(page.factor))page.factor=modelData.scales.includes(1)?1:modelData.scales[0]
                    }
                }
            }
        }
        Caption {text:"Escala";color:Hub.muted;font.pixelSize:14}
        Flow {
            width:parent.width;spacing:6
            Repeater {
                model:page.scales
                Chip {
                    required property real modelData
                    text:Math.round(100*modelData)+" %";size:14;pad:10
                    active:Math.abs(page.factor-modelData)<.0001;onClicked:page.factor=modelData
                }
            }
        }
        Caption {
            visible:page.others.length>0
            text:page.output?.mirror?"Duplicando "+page.output.mirror:"Posición respecto a "+page.reference
            color:Hub.muted;font.pixelSize:14
        }
        Flow {
            width:parent.width;visible:page.others.length>1;spacing:7
            Repeater {
                model:page.others
                Chip {required property var modelData;text:modelData.name;active:page.reference===text;onClicked:page.reference=text}
            }
        }
        Flow {
            width:parent.width;visible:page.others.length>0;spacing:7
            Repeater {
                model:[["keep","Actual"],["left","Izquierda"],["right","Derecha"],["top","Arriba"],["bottom","Abajo"],["mirror","Duplicar"]]
                Chip {required property var modelData;text:modelData[1];size:14;active:page.side===modelData[0];onClicked:page.side=modelData[0]}
            }
        }
        Caption {
            width:parent.width;wrapMode:Text.Wrap;color:Hub.muted;font.pixelSize:14
            text:Hub.isRecording?"Termina la grabación para cambiar las pantallas.":
                 "Tendrás 20 segundos para confirmar la nueva distribución."
        }
        Chip {text:"Probar cambios";glyph:"monitor";solid:true;enabled:page.changed && !Hub.isRecording && page.factor>0;onClicked:page.apply()}
    }
}
