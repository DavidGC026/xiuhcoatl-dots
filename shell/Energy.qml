import QtQuick
import QtQuick.Shapes

Column {
    id:energy
    spacing:10
    property var info:null
    property string failure:""
    property string denied:""
    property string wanted:""
    property bool sent:false
    readonly property int half:Math.floor((width-10)*.5)
    readonly property string mode:info?.state ?? ""
    readonly property int level:info?.level ?? -1
    readonly property bool hasPack:info?!!info.battery:Hub.hasBattery
    readonly property bool low:level>=0 && level<=15 && mode!=="charging"
    readonly property color tint:low?"#ff657b":Hub.gold
    readonly property var packs:info?.packs ?? []
    readonly property var profiles:info?.profiles ?? null
    readonly property bool ready:profiles?.state==="ready"
    readonly property var modes:[
        {id:"power-saver",label:"Ahorro",glyph:"battery"},
        {id:"balanced",label:"Equilibrado",glyph:"sliders"},
        {id:"performance",label:"Rendimiento",glyph:"bolt"}
    ]
    readonly property string headline:{
        if(!info)return failure?"Sin lectura":"Leyendo energía"
        switch(mode) {
        case "charging":return "Cargando"
        case "discharging":return "Usando batería"
        case "full":return "Carga completa"
        case "plugged":return "Conectado sin cargar"
        case "none":return "Sin batería"
        default:return "Estado sin dato"
        }
    }
    readonly property string span:{
        const m=info?.minutes ?? 0
        if(m<=0)return ""
        const h=Math.floor(m/60), rest=m%60
        return h?h+" h"+(rest?" "+rest+" min":""):rest+" min"
    }
    readonly property string hint:{
        if(!info)return failure
        if(mode==="none")return "Equipo alimentado por corriente"
        if(mode==="charging")return !span?"Tiempo sin estimar":info.limit?"para llegar al "+info.limit+"%":"para carga completa"
        if(mode==="discharging")return span?"de autonomía estimada":"Autonomía sin estimar"
        return info.limit?"Límite de carga al "+info.limit+"%":""
    }
    readonly property string note:{
        if(!info)return ""
        if(denied)return denied
        if(wanted)return "Aplicando "+label(wanted)
        if(profiles?.state==="missing")return "Falta power-profiles-daemon para usar perfiles"
        if(!ready)return "El servicio de perfiles no responde"
        if(Hub.lab)return "El modo de prueba no cambia perfiles"
        const weak=profiles.items.find(p=>p.degraded)
        if(weak)return label(weak.id)+" limitado"+(weak.reason?" por "+weak.reason:" por el sistema")
        const gone=profiles.items.filter(p=>!p.available).map(p=>label(p.id))
        return gone.length?gone.join(" y ")+(gone.length>1?" no disponibles":" no disponible")+" en este equipo":""
    }

    function label(id) {return modes.find(m=>m.id===id)?.label ?? ""}
    function refresh() {if(!req.busy && !wanted)req.send(["energy","status"])}
    function choose(id) {
        if(wanted || !ready || Hub.lab || id===profiles.active)return
        denied=""
        wanted=id
        flush()
    }
    function flush() {
        if(!wanted || sent || req.busy)return
        sent=true
        req.send(["energy","set",wanted])
    }
    function step(from,delta) {
        for(let i=from+delta;i>=0 && i<choices.count;i+=delta) {
            const next=choices.itemAt(i)
            if(next?.enabled) {next.forceActiveFocus();return}
        }
    }
    function reveal(item) {
        let view=energy.parent
        while(view && view.contentY===undefined)view=view.parent
        if(!view)return
        const top=item.mapToItem(view.contentItem,0,0).y
        const bottom=top+item.height
        if(top<view.contentY)view.contentY=Math.max(0,top-8)
        else if(bottom>view.contentY+view.height)
            view.contentY=Math.max(0,Math.min(view.contentHeight,bottom+8)-view.height)
    }

    component Ring:Rectangle {
        anchors.fill:parent;radius:16;color:"transparent"
        border.color:Hub.gold;border.width:2
        visible:!!parent?.activeFocus
    }
    component Bar:Rectangle {
        id:bar
        property real value:0
        property color ink:Hub.gold
        height:4;radius:2;color:"#503235"
        Rectangle {
            width:bar.width*Math.max(0,Math.min(100,bar.value))/100
            height:bar.height;radius:bar.radius;color:bar.ink
        }
    }
    component Metric:Rectangle {
        id:metric
        property string label:""
        property string value:""
        property real portion:-1
        height:66;radius:16
        color:Qt.alpha(Hub.gold,.034);border.width:1;border.color:Qt.alpha(Hub.gold,.125)
        Accessible.role:Accessible.StaticText
        Accessible.name:label+" "+(value || "Sin dato")
        Caption {
            x:14;y:9;width:metric.width-28
            text:metric.label;color:Hub.muted;font.pixelSize:13;font.weight:Font.Normal
        }
        Caption {
            x:14;y:29;width:metric.width-28;height:24
            text:metric.value || "Sin dato";color:metric.value?Hub.pale:Hub.muted
            font.pixelSize:18;fontSizeMode:Text.HorizontalFit;minimumPixelSize:13
        }
        Bar {visible:metric.portion>=0;x:14;y:55;width:metric.width-28;value:metric.portion}
    }

    Request {
        id:req
        onDone:result=>{
            const change=energy.sent
            energy.sent=false
            if(change)energy.wanted=""
            const error=result?(result.error || ""):"Respuesta no válida"
            if(error) {
                if(change)energy.denied=error
                else energy.failure=error
                return
            }
            energy.failure=""
            energy.info=result
        }
        // La elección hecha durante una lectura se envía al terminar esta.
        onBusyChanged:if(!busy)Qt.callLater(energy.flush)
    }
    Timer {
        running:energy.visible;interval:8000;repeat:true;triggeredOnStart:true
        onTriggered:energy.refresh()
    }
    Connections {
        target:Hub
        function onChargingChanged() {energy.refresh()}
    }

    Rectangle {
        width:energy.width;height:148;radius:20
        border.width:1;border.color:Qt.alpha(energy.tint,.24)
        gradient:Gradient {
            orientation:Gradient.Horizontal
            GradientStop {position:0;color:Qt.alpha(Hub.red,.17)}
            GradientStop {position:1;color:Qt.alpha(Hub.gold,.04)}
        }
        Item {
            id:gauge
            property real shown:energy.hasPack?Math.max(0,energy.level):0
            Behavior on shown {NumberAnimation {duration:420;easing.type:Easing.OutCubic}}
            x:14;width:116;height:116;anchors.verticalCenter:parent.verticalCenter
            Accessible.role:Accessible.StaticText
            Accessible.name:!energy.hasPack?"Sin batería":energy.level<0?"Nivel sin dato":"Batería al "+energy.level+"%"
            Shape {
                anchors.fill:parent
                preferredRendererType:Shape.CurveRenderer
                ShapePath {
                    strokeWidth:9;strokeColor:"#503235";fillColor:"transparent";capStyle:ShapePath.RoundCap
                    PathAngleArc {centerX:58;centerY:58;radiusX:51;radiusY:51;startAngle:135;sweepAngle:270}
                }
            }
            Shape {
                anchors.fill:parent;visible:gauge.shown>0
                preferredRendererType:Shape.CurveRenderer
                ShapePath {
                    strokeWidth:9;strokeColor:energy.tint;fillColor:"transparent";capStyle:ShapePath.RoundCap
                    PathAngleArc {centerX:58;centerY:58;radiusX:51;radiusY:51;startAngle:135;sweepAngle:270*gauge.shown/100}
                }
            }
            Caption {
                visible:energy.hasPack
                anchors.centerIn:parent;width:78;height:34
                horizontalAlignment:Text.AlignHCenter
                text:energy.level<0?"—":energy.level+"%"
                color:energy.low?energy.tint:Hub.pale
                font.family:Hub.tech;font.pixelSize:25;fontSizeMode:Text.HorizontalFit;minimumPixelSize:14
            }
            Glyph {
                name:energy.hasPack && energy.mode!=="charging"?"battery":"bolt";ink:energy.tint
                width:energy.hasPack?20:38
                x:(gauge.width-width)/2;y:energy.hasPack?91:(gauge.height-height)/2
            }
        }
        Column {
            x:146;width:parent.width-x-12;spacing:4
            anchors.verticalCenter:parent.verticalCenter
            Caption {
                width:parent.width;text:energy.headline
                color:energy.tint;wrapMode:Text.WordWrap;maximumLineCount:2
            }
            Caption {
                visible:energy.span.length>0
                width:parent.width;height:34;text:energy.span
                font.pixelSize:27;font.weight:Font.DemiBold;fontSizeMode:Text.HorizontalFit;minimumPixelSize:16
            }
            Caption {
                visible:text.length>0
                width:parent.width;text:energy.hint
                color:Hub.muted;font.pixelSize:14;font.weight:Font.Normal;wrapMode:Text.WordWrap;maximumLineCount:2
            }
            Caption {
                visible:energy.hasPack && typeof energy.info?.ac==="boolean"
                width:parent.width;text:energy.info?.ac?"Cargador conectado":"Sin cargador"
                color:energy.info?.ac?Hub.gold:Hub.muted;font.pixelSize:13;font.weight:Font.Normal
            }
        }
    }

    Grid {
        visible:energy.hasPack
        columns:2;spacing:10
        Metric {
            width:energy.half
            label:energy.mode==="charging"?"Potencia de carga":energy.mode==="discharging"?"Consumo":"Potencia"
            value:!energy.info?"—":energy.info.power?energy.info.power.toFixed(1)+" W":""
        }
        Metric {
            width:energy.half;label:"Salud"
            portion:energy.info?.health ?? -1
            value:!energy.info?"—":portion>=0?portion+"%":""
        }
        Metric {
            width:energy.half;label:"Capacidad"
            value:{
                if(!energy.info)return "—"
                const full=energy.info.full, design=energy.info.design
                return !full?"":design?full.toFixed(1)+" de "+design.toFixed(1)+" Wh":full.toFixed(1)+" Wh"
            }
        }
        Metric {
            width:energy.half;label:"Ciclos"
            value:!energy.info?"—":energy.packs.filter(p=>p.cycles).map(p=>p.cycles).join(" · ")
        }
    }

    Repeater {
        model:energy.packs.length>1?energy.packs:[]
        Item {
            id:pack
            required property var modelData
            width:energy.width;height:36
            Caption {
                x:4;width:parent.width-70
                text:pack.modelData.name+(pack.modelData.health!==null?"  ·  Salud "+pack.modelData.health+"%":"")
                font.pixelSize:14;color:Hub.muted
            }
            Caption {
                anchors.right:parent.right;anchors.rightMargin:4
                text:pack.modelData.level!==null?pack.modelData.level+"%":"—"
                font.pixelSize:14;color:Hub.gold
            }
            Bar {x:4;y:26;width:parent.width-8;value:pack.modelData.level ?? 0}
        }
    }

    Caption {x:4;width:energy.width-8;text:"Perfil de energía";color:Hub.muted;font.pixelSize:14}
    Row {
        id:row
        visible:!energy.info || energy.ready
        width:energy.width;spacing:8
        Repeater {
            id:choices
            model:energy.modes
            Rectangle {
                id:tile
                required property var modelData
                required property int index
                readonly property var entry:energy.profiles?.items.find(p=>p.id===modelData.id) ?? null
                readonly property bool current:energy.profiles?.active===modelData.id
                readonly property bool lit:current || energy.wanted===modelData.id
                readonly property color ink:entry?.degraded?"#ff657b":Hub.gold
                width:Math.floor((row.width-16)/3);height:78;radius:16
                enabled:energy.ready && !Hub.lab && !!entry?.available
                opacity:enabled || current?1:.45
                color:Qt.alpha(ink,touch.pressed?.19:touch.containsMouse?.13:lit?.12:.034)
                border.width:1;border.color:Qt.alpha(ink,lit?.55:touch.containsMouse?.35:.125)
                Behavior on color {ColorAnimation {duration:105}}
                activeFocusOnTab:true
                onActiveFocusChanged:if(activeFocus)energy.reveal(tile)
                Keys.onReturnPressed:energy.choose(modelData.id)
                Keys.onEnterPressed:energy.choose(modelData.id)
                Keys.onSpacePressed:energy.choose(modelData.id)
                Keys.onLeftPressed:energy.step(index,-1)
                Keys.onRightPressed:energy.step(index,1)
                Accessible.role:Accessible.RadioButton
                Accessible.name:modelData.label
                Accessible.checkable:true
                Accessible.checked:current
                Accessible.onPressAction:energy.choose(modelData.id)
                Glyph {
                    name:tile.modelData.glyph;ink:tile.lit || tile.entry?.degraded?tile.ink:Hub.muted
                    width:23;y:14;anchors.horizontalCenter:parent.horizontalCenter
                }
                Caption {
                    x:5;y:45;width:parent.width-10;height:22
                    text:tile.modelData.label;horizontalAlignment:Text.AlignHCenter
                    color:tile.lit?Hub.gold:Hub.pale
                    font.pixelSize:14;fontSizeMode:Text.HorizontalFit;minimumPixelSize:12
                }
                Ring {}
                MouseArea {
                    id:touch;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                    onClicked:energy.choose(tile.modelData.id)
                }
            }
        }
    }
    Caption {
        visible:text.length>0
        x:4;width:energy.width-8;text:energy.note
        color:energy.denied?"#ff657b":Hub.muted
        font.pixelSize:13;font.weight:Font.Normal;wrapMode:Text.WordWrap
    }

    LineItem {
        id:alerts
        visible:energy.hasPack
        width:energy.width;glyph:"bell";title:"Avisos de batería"
        detail:active?"Al 15% y al 5%":"Desactivados"
        toggle:true;active:!!Hub.options.batteryAlerts
        onClicked:Hub.options.batteryAlerts=!Hub.options.batteryAlerts
        activeFocusOnTab:true
        onActiveFocusChanged:if(activeFocus)energy.reveal(alerts)
        Keys.onReturnPressed:clicked()
        Keys.onEnterPressed:clicked()
        Keys.onSpacePressed:clicked()
        Accessible.checkable:true
        Accessible.checked:active
        Ring {}
    }
    Caption {
        visible:!!energy.info && energy.failure.length>0
        x:4;width:energy.width-8;text:"No se pudo actualizar, se muestra la última lectura"
        color:Hub.muted;font.pixelSize:13;font.weight:Font.Normal;wrapMode:Text.WordWrap
    }
}
