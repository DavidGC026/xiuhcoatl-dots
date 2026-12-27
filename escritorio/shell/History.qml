import QtQuick
import QtQuick.Controls as QQC

Column {
    id:history
    spacing:12
    property string filter:"all"
    property int limit:12
    property var items:[]
    property var missing:[]
    property var thumbs:({})
    property var current:null
    property int lastIndex:0
    property bool more:false
    property bool loaded:false
    property bool again:false
    property bool refocus:false
    property bool failed:false
    property string problem:""
    property string message:""
    property string mode:""
    property string doing:""
    property string asking:""
    property real cutStart:0
    property real cutEnd:0
    readonly property bool canPreview:!missing.includes("ffmpeg") && !missing.includes("ffprobe")
    readonly property bool isVideo:current?.kind==="video"
    readonly property real clipLength:Math.floor((thumbs[current?.token]?.duration || 0)*10)/10
    readonly property bool validCut:cutEnd-cutStart>=.499 && cutStart>=0 && cutEnd<=clipLength
    readonly property bool trimming:job.busy && doing==="trim"

    function reload() {
        if(feed.busy){again=true;return}
        again=false
        feed.send(["history","list",filter,String(limit)])
    }
    function pump() {
        if(shots.busy || !canPreview)return
        const next=[current].concat(items).find(i=>i && !thumbs[i.token])
        if(!next)return
        asking=next.token
        shots.send(["history","thumb",asking])
    }
    function choose(kind) {
        if(kind===filter)return
        filter=kind;limit=12;items=[];more=false;loaded=false;message=""
        reload()
    }
    function show(item,index) {
        lastIndex=index;current=item;mode="";message=""
        pump()
        focusOn(openButton)
    }
    function leave() {
        current=null;mode="";message=""
        focusOn(cards.itemAt(Math.min(lastIndex,cards.count-1)))
    }
    function act(action,extra) {
        if(job.busy || !current)return
        doing=action;message="";failed=false
        job.send(["history",action,current.token].concat(extra || []))
    }
    function startTrim() {
        cutStart=0;cutEnd=clipLength;message="";mode="trim"
    }
    function setCut(first,text) {
        const m=/^(?:([0-9]{1,4}):)?([0-9]{1,5}(?:[.,][0-9])?)$/.exec(text.trim())
        if(!m)return
        const s=Number(m[1] || 0)*60+Number(m[2].replace(",","."))
        if(first)cutStart=Math.max(0,Math.min(s,cutEnd-.5))
        else cutEnd=Math.min(clipLength,Math.max(s,cutStart+.5))
    }
    function clock(s) {
        const t=Math.round(s)
        return Math.floor(t/60)+":"+String(t%60).padStart(2,"0")
    }
    function precise(s) {
        const t=Math.round(s*10)
        return Math.floor(t/600)+":"+((t%600)/10).toFixed(1).padStart(4,"0")
    }
    function date(item) {return item?Hub.locale.toString(new Date(item.when),"d MMM yyyy · HH:mm"):""}
    function size(bytes) {
        if(bytes<1e6)return Math.max(1,Math.round(bytes/1e3))+" kB"
        return bytes<1e9?Hub.locale.toString(bytes/1e6,"f",1)+" MB":Hub.locale.toString(bytes/1e9,"f",2)+" GB"
    }
    function detail(item) {
        if(!item)return ""
        const seconds=thumbs[item.token]?.duration || 0
        return (seconds?clock(seconds)+" · ":"")+size(item.size)
    }
    function focusOn(item) {settle.target=item;settle.restart()}
    function reveal(item) {
        let view=history.parent
        while(view && view.contentY===undefined)view=view.parent
        if(!view)return
        const y=item.mapToItem(view.contentItem,0,0).y
        if(y<view.contentY)view.contentY=Math.max(0,y-8)
        else if(y+item.height>view.contentY+view.height)
            view.contentY=Math.max(0,Math.min(y+item.height+8,view.contentHeight)-view.height)
    }
    Component.onCompleted:reload()
    Keys.onEscapePressed:e=>{
        if(!current || job.busy)e.accepted=false
        else if(mode){mode="";focusOn(openButton)}
        else leave()
    }

    // Espera a que la columna termine de acomodarse antes de mover el foco.
    Timer {
        id:settle
        property var target:null
        interval:40
        onTriggered:if(target){target.forceActiveFocus();history.reveal(target)}
    }
    Connections {
        target:Hub
        function onIsRecordingChanged() {if(!Hub.isRecording)history.reload()}
    }
    Request {
        id:feed
        onBusyChanged:if(!busy && history.again)Qt.callLater(history.reload)
        onDone:result=>{
            if(history.again)return
            history.loaded=true
            history.problem=result?.items?"":result?.error || "No se pudo leer el historial"
            if(history.problem)return
            history.missing=result.missing || []
            history.more=!!result.more
            history.items=result.items
            if(history.refocus)history.focusOn(cards.itemAt(Math.min(history.lastIndex,cards.count-1)))
            history.refocus=false
            Qt.callLater(history.pump)
        }
    }
    Request {
        id:shots
        onBusyChanged:if(!busy)Qt.callLater(history.pump)
        onDone:result=>{
            const next=Object.assign({},history.thumbs)
            next[history.asking]=result?.image?result:{image:"",duration:0}
            history.thumbs=next
        }
    }
    Request {
        id:job
        onDone:result=>{
            const action=history.doing
            history.doing=""
            history.failed=!result?.done
            if(history.failed) {
                history.message=result?.error || "No se pudo completar la acción"
                if(action==="trash"){history.mode="";history.focusOn(openButton)}
                return
            }
            if(action==="open" || action==="folder" || action==="edit"){Hub.close();return}
            if(action==="copy"){history.message=history.isVideo?"Video copiado como archivo":"Foto copiada";return}
            if(action==="trash"){history.leave();history.refocus=true}
            else {
                history.mode=""
                history.limit=Math.min(600,history.limit+1)
                history.focusOn(openButton)
            }
            history.message=action==="trash"?"Captura enviada a la papelera":"Recorte guardado como video nuevo"
            history.reload()
        }
    }

    component Press:Chip {
        id:press
        activeFocusOnTab:true
        border.width:activeFocus?2:plain && !active || solid?0:1
        border.color:activeFocus?Hub.pale:Qt.alpha(accent,active || hovered?.42:.14)
        Keys.onPressed:e=>{
            if(e.key!==Qt.Key_Return && e.key!==Qt.Key_Enter && e.key!==Qt.Key_Space)return
            e.accepted=true
            if(!e.isAutoRepeat)press.clicked()
        }
    }
    component Knob:Rectangle {
        width:18;height:18;radius:9;color:Hub.gold
        border.width:2;border.color:activeFocus?Hub.pale:"#39171b"
    }
    component TimeField:Rectangle {
        id:field
        property string label:""
        property string value:""
        signal edited(string text)
        height:44;radius:13;color:"#1c1116";border.color:input.activeFocus?Hub.gold:Hub.line
        onActiveFocusChanged:if(activeFocus)input.forceActiveFocus()
        Caption {x:12;anchors.verticalCenter:parent.verticalCenter;text:field.label;color:Hub.muted;font.pixelSize:14}
        TextInput {
            id:input
            anchors.right:parent.right;anchors.rightMargin:12;anchors.verticalCenter:parent.verticalCenter
            width:Math.max(40,parent.width-76);horizontalAlignment:TextInput.AlignRight
            text:field.value;color:Hub.pale;font.family:"Fira Sans";font.pixelSize:16
            activeFocusOnTab:true;selectByMouse:true;selectionColor:"#98142e";clip:true;maximumLength:9
            Accessible.name:field.label
            onEditingFinished:{field.edited(text);text=Qt.binding(()=>field.value)}
        }
    }

    // Lista
    Item {
        visible:!history.current
        width:parent.width;height:38
        Row {
            spacing:7
            Repeater {
                model:[["all","Todo"],["photo","Fotos"],["video","Videos"]]
                Press {
                    required property var modelData
                    text:modelData[1];active:history.filter===modelData[0]
                    onClicked:history.choose(modelData[0])
                }
            }
        }
        Press {
            anchors.right:parent.right
            glyph:"restart";tip:"Actualizar";enabled:!feed.busy
            onClicked:{history.message="";history.thumbs=({});history.reload()}
        }
    }
    Caption {
        visible:text.length>0
        width:parent.width;wrapMode:Text.Wrap;font.pixelSize:14
        color:history.problem || history.failed?"#ff667b":Hub.gold
        text:history.current?"":history.problem || history.message
    }
    Caption {
        visible:history.missing.length>0
        width:parent.width;wrapMode:Text.Wrap;font.pixelSize:14;color:Hub.muted
        text:"Herramientas por instalar · "+history.missing.join(", ")
    }
    Caption {
        visible:!history.current && !history.loaded
        width:parent.width;height:90;horizontalAlignment:Text.AlignHCenter
        text:"Buscando capturas";color:Hub.muted
    }
    Column {
        visible:!history.current && history.loaded && !history.problem && !history.items.length
        width:parent.width;spacing:14;topPadding:22;bottomPadding:18
        Glyph {name:history.filter==="video"?"film":"camera";width:38;ink:Hub.muted;anchors.horizontalCenter:parent.horizontalCenter}
        Caption {
            width:parent.width;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.Wrap
            text:history.filter==="video"?"Aún no hay videos":history.filter==="photo"?"Aún no hay fotos":"Aún no hay capturas"
        }
        Caption {
            visible:Hub.isRecording
            width:parent.width;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.Wrap
            text:"La grabación en curso aparecerá al finalizar";color:Hub.muted;font.pixelSize:14
        }
        Row {
            anchors.horizontalCenter:parent.horizontalCenter;spacing:8
            Press {
                visible:history.filter!=="video";glyph:"camera";text:"Tomar foto"
                onClicked:Hub.act(["panel-action","screenshot"])
            }
            Press {
                visible:history.filter!=="photo" && !Hub.isRecording;glyph:"record";text:"Grabar video"
                onClicked:Hub.act(["panel-action","record"])
            }
        }
    }
    Grid {
        id:grid
        readonly property int cell:Math.floor((width-spacing*(columns-1))/columns)
        visible:!history.current && history.items.length>0
        width:parent.width;spacing:10;columns:width<430?2:3
        Repeater {
            id:cards
            model:history.items
            Rectangle {
                id:card
                required property var modelData
                required property int index
                readonly property bool video:modelData.kind==="video"
                width:grid.cell;height:shot.height+58;radius:14
                color:hit.containsMouse?Hub.soft:"#0fffd991"
                border.width:activeFocus?2:1
                border.color:activeFocus?Hub.gold:hit.containsMouse?Hub.line:"#3e2c24"
                activeFocusOnTab:true
                onActiveFocusChanged:if(activeFocus)history.reveal(card)
                Accessible.role:Accessible.Button
                Accessible.name:(video?"Video ":"Foto ")+history.date(modelData)
                Accessible.onPressAction:history.show(modelData,index)
                Keys.onPressed:e=>{
                    const steps={[Qt.Key_Left]:-1,[Qt.Key_Right]:1,[Qt.Key_Up]:-grid.columns,[Qt.Key_Down]:grid.columns}
                    if(steps[e.key]!==undefined)cards.itemAt(index+steps[e.key])?.forceActiveFocus()
                    else if(e.key===Qt.Key_Return || e.key===Qt.Key_Enter || e.key===Qt.Key_Space)history.show(modelData,index)
                    else return
                    e.accepted=true
                }
                Rectangle {
                    id:shot
                    x:6;y:6;width:parent.width-12;height:Math.round(width*9/16);radius:9;color:"#0a0608"
                    Image {
                        id:picture
                        anchors.fill:parent;asynchronous:true;fillMode:Image.PreserveAspectFit
                        source:history.thumbs[card.modelData.token]?.image || ""
                    }
                    Glyph {
                        anchors.centerIn:parent;width:26;ink:Hub.muted;opacity:.6
                        visible:picture.status!==Image.Ready;name:card.video?"film":"wallpaper"
                    }
                    Rectangle {
                        visible:card.video && picture.status===Image.Ready
                        x:6;y:parent.height-height-6;width:24;height:24;radius:8;color:"#c0170e11"
                        Glyph {anchors.centerIn:parent;width:14;name:"play"}
                    }
                }
                Caption {
                    x:10;y:shot.height+11;width:parent.width-20
                    text:history.date(card.modelData);font.pixelSize:14
                }
                Caption {
                    x:10;y:shot.height+32;width:parent.width-20
                    text:history.detail(card.modelData);font.pixelSize:13;font.weight:Font.Normal;color:Hub.muted
                }
                MouseArea {
                    id:hit;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                    onClicked:history.show(card.modelData,card.index)
                }
            }
        }
    }
    Press {
        visible:!history.current && history.more
        anchors.horizontalCenter:parent.horizontalCenter
        text:"Mostrar más";glyph:"down";enabled:!feed.busy
        onClicked:{
            history.lastIndex=history.items.length;history.refocus=true
            history.limit=Math.min(600,history.limit+12);history.reload()
        }
    }

    // Detalle
    Item {
        visible:!!history.current
        width:parent.width;height:44
        Press {
            id:backButton
            anchors.verticalCenter:parent.verticalCenter
            glyph:"back";tip:"Volver al historial";enabled:!job.busy;onClicked:history.leave()
        }
        Column {
            x:backButton.width+12;width:parent.width-x;spacing:3;anchors.verticalCenter:parent.verticalCenter
            Caption {width:parent.width;text:history.date(history.current)}
            Caption {
                width:parent.width;font.pixelSize:14;font.weight:Font.Normal;color:Hub.muted
                text:(history.isVideo?"Video · ":"Foto · ")+history.detail(history.current)
            }
        }
    }
    Rectangle {
        visible:!!history.current
        width:parent.width;height:Math.min(300,Math.round(width*9/16))
        radius:16;color:"#0a0608";border.color:"#3e2c24"
        Image {
            id:large
            anchors.fill:parent;anchors.margins:6;asynchronous:true;fillMode:Image.PreserveAspectFit
            source:history.thumbs[history.current?.token]?.image || ""
        }
        Glyph {
            anchors.centerIn:parent;width:38;ink:Hub.muted;opacity:.6
            visible:large.status!==Image.Ready;name:history.isVideo?"film":"wallpaper"
        }
    }
    Flow {
        visible:!!history.current && !history.mode
        width:parent.width;spacing:8
        enabled:!job.busy
        Press {
            id:openButton
            glyph:history.isVideo?"play":"arrow";text:"Abrir";enabled:!history.missing.includes("gio")
            onClicked:history.act("open")
        }
        Press {
            visible:!history.isVideo;glyph:"pencil";text:"Editar";enabled:!history.missing.includes("satty")
            onClicked:history.act("edit")
        }
        Press {
            visible:history.isVideo;glyph:"scissors";text:"Recortar"
            enabled:history.canPreview && history.clipLength>=.5
            onClicked:history.startTrim()
        }
        Press {
            glyph:"clipboard";text:"Copiar";enabled:!history.missing.includes("wl-copy")
            onClicked:history.act("copy")
        }
        Press {glyph:"share";text:"Compartir";onClicked:Hub.shareCapture(history.current.token)}
        Press {
            glyph:"folder";text:"Mostrar carpeta";enabled:!history.missing.includes("gio")
            onClicked:history.act("folder")
        }
        Press {
            glyph:"trash";text:"Eliminar";destructive:true;enabled:!history.missing.includes("gio")
            onClicked:{history.message="";history.mode="trash";history.focusOn(keepButton)}
        }
    }
    Column {
        visible:!!history.current && history.mode==="trash"
        width:parent.width;spacing:10
        Caption {width:parent.width;wrapMode:Text.Wrap;text:"¿Enviar esta captura a la papelera?"}
        Flow {
            width:parent.width;spacing:8;enabled:!job.busy
            Press {id:keepButton;text:"Cancelar";onClicked:{history.mode="";history.focusOn(openButton)}}
            Press {glyph:"trash";text:"Enviar a la papelera";destructive:true;active:true;onClicked:history.act("trash")}
        }
    }
    Caption {
        visible:!!history.current && text.length>0
        width:parent.width;wrapMode:Text.Wrap;font.pixelSize:14
        color:history.failed?"#ff667b":Hub.gold;text:history.message
    }
    Loader {
        width:parent.width
        active:!!history.current && history.mode==="trim"
        visible:active
        sourceComponent:Column {
            id:cutter
            spacing:10
            Component.onCompleted:history.focusOn(startField)
            QQC.RangeSlider {
                id:range
                width:parent.width;height:34;enabled:!job.busy
                from:0;to:history.clipLength;stepSize:.1
                first.value:history.cutStart
                second.value:history.cutEnd
                first.onMoved:history.cutStart=Math.round(first.value*10)/10
                second.onMoved:history.cutEnd=Math.round(second.value*10)/10
                background:Rectangle {
                    x:range.leftPadding;y:(range.height-height)/2
                    width:range.availableWidth;height:7;radius:4;color:"#503235"
                    Rectangle {
                        x:range.first.visualPosition*parent.width;height:parent.height;radius:4;color:"#ff9951"
                        width:(range.second.visualPosition-range.first.visualPosition)*parent.width
                    }
                }
                first.handle:Knob {
                    x:range.leftPadding+range.first.visualPosition*(range.availableWidth-width)
                    y:(range.height-height)/2
                }
                second.handle:Knob {
                    x:range.leftPadding+range.second.visualPosition*(range.availableWidth-width)
                    y:(range.height-height)/2
                }
            }
            Row {
                width:parent.width;spacing:10;enabled:!job.busy
                TimeField {
                    id:startField
                    width:Math.floor((parent.width-10)/2);label:"Inicio";value:history.precise(history.cutStart)
                    onEdited:text=>history.setCut(true,text)
                }
                TimeField {
                    width:startField.width;label:"Fin";value:history.precise(history.cutEnd)
                    onEdited:text=>history.setCut(false,text)
                }
            }
            Caption {
                width:parent.width;wrapMode:Text.Wrap;font.pixelSize:14;font.weight:Font.Normal
                color:history.validCut?Hub.muted:"#ff667b"
                text:history.trimming?"Creando el recorte. Si cierras el panel se cancela"
                     :history.validCut?"Se guardará un video nuevo de "+history.precise(history.cutEnd-history.cutStart)
                     :"El recorte debe durar al menos medio segundo"
            }
            Rectangle {
                id:track
                visible:history.trimming
                width:parent.width;height:5;radius:3;color:"#503235";clip:true
                Rectangle {
                    width:track.width*.3;height:parent.height;radius:3;color:Hub.gold
                    NumberAnimation on x {
                        running:history.trimming;loops:Animation.Infinite;duration:1300
                        from:-track.width*.3;to:track.width
                    }
                }
            }
            Flow {
                width:parent.width;spacing:8;enabled:!job.busy
                Press {text:"Cancelar";onClicked:{history.mode="";history.focusOn(openButton)}}
                Press {
                    glyph:"scissors";text:"Guardar recorte";active:true;enabled:history.validCut
                    onClicked:history.act("trim",[history.cutStart.toFixed(1),history.cutEnd.toFixed(1)])
                }
            }
        }
    }
}
