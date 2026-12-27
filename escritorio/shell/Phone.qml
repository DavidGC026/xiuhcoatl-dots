import QtQuick

Column {
    id:phone
    spacing:11
    property var info:({})
    property string device:""
    property string action:""
    property string last:""
    property string title:""
    property string fileKey:""
    property string message:""
    property bool failure:false
    readonly property var devices:info.devices || []
    readonly property string selected:devices.find(d=>d.id===device)?.name || ""
    function request(verb,args) {
        if(worker.busy)return
        last=verb
        message=""
        worker.send(["phone",verb].concat(args||[]))
    }
    function refresh() { action="";fileKey="";request("status",[Hub.shareToken]) }
    function ask(verb,detail) {
        message=""
        action=verb
        title=detail
    }
    function accept() {
        const verb=action
        action=""
        let args=[device]
        if(verb==="capture")args.push(Hub.shareToken)
        if(verb==="file")args.push(fileKey)
        request(verb,args)
    }
    Component.onCompleted:refresh()
    Request {
        id:worker
        onDone: result=>{
            phone.failure=!!result.error
            phone.message=result.error || result.message || ""
            if(result.error)return
            if(phone.last==="status"){
                phone.info=result
                if(!phone.selected)phone.device=phone.devices[0]?.id || ""
            }
            if(phone.last==="copied"){
                phone.fileKey=result.token
                phone.ask("file","Enviar "+result.file)
            }
            if(result.sent){
                phone.fileKey=""
                Hub.shareToken=""
            }
            if(result.close)Hub.close()
        }
    }
    Rectangle {
        width:parent.width;radius:20;color:Qt.alpha(Hub.gold,.065);border.color:Hub.line;height:92
        Glyph {x:16;anchors.verticalCenter:parent.verticalCenter;width:35;ink:Hub.gold;name:"phone"}
        Column {
            x:62;anchors.verticalCenter:parent.verticalCenter;width:parent.width-123;spacing:6
            Caption {width:parent.width;font.pixelSize:19;text:phone.selected || "KDE Connect"}
            Caption {
                width:parent.width;font.pixelSize:14
                color:phone.selected?"#83e7c2":Hub.muted
                text:worker.busy?"Un momento…":phone.selected?"Vinculado y disponible":phone.info.kde===false?"Falta KDE Connect":"Sin teléfono conectado"
            }
        }
        Chip {anchors.right:parent.right;anchors.rightMargin:13;anchors.verticalCenter:parent.verticalCenter
            glyph:"restart";tip:"Buscar teléfonos";enabled:!worker.busy;onClicked:phone.refresh()}
    }
    Caption {
        x:4;width:parent.width-8;wrapMode:Text.Wrap;font.pixelSize:15;visible:!!text
        color:phone.failure?"#ff8896":Hub.gold;text:phone.message
    }
    Column {
        visible:!phone.selected;spacing:11;width:parent.width
        Caption {
            width:parent.width;wrapMode:Text.Wrap;font.pixelSize:15;lineHeight:1.22;color:Hub.muted
            text:phone.info.kde===false?"Instala kdeconnect en DVG OS y KDE Connect en tu teléfono.":
                "Conecta ambos equipos a la misma red. Abre KDE Connect en el celular, acepta la vinculación y vuelve a buscar aquí."
        }
        Chip {
            visible:!!phone.info.pair;solid:true;glyph:"link";text:"Vincular en KDE Connect"
            onClicked:Hub.launch(["kdeconnect-app"])
        }
    }
    Repeater {
        model:phone.devices.length>1?phone.devices:[]
        LineItem {
            required property var modelData
            glyph:"phone";title:modelData.name;small:true;active:phone.device===modelData.id
            enabled:!worker.busy
            onClicked:{phone.device=modelData.id;phone.action="";phone.message=""}
        }
    }
    Rectangle {
        visible:phone.action!=="";width:parent.width;height:choice.implicitHeight+28
        color:Qt.alpha(Hub.gold,.06);radius:16;border.color:Hub.line
        Column {
            id:choice;width:parent.width-28;x:14;y:14;spacing:9
            Caption {text:phone.title;wrapMode:Text.Wrap;width:parent.width;maximumLineCount:4}
            Caption {width:parent.width;text:"Destino · "+phone.selected;color:Hub.gold;wrapMode:Text.Wrap;font.pixelSize:15}
            Row {
                spacing:10
                Chip {text:"Cancelar";onClicked:phone.action=""}
                Chip {text:phone.action==="ring"?"Hacer sonar":"Enviar";solid:true;onClicked:phone.accept()}
            }
        }
    }
    Column {
        width:parent.width;spacing:8;visible:phone.selected!=="" && !phone.action;enabled:!worker.busy
        LineItem {
            visible:!!Hub.shareToken && !!phone.info.capture
            title:"Enviar captura";detail:phone.info.capture || "";glyph:"share";active:true
            onClicked:phone.ask("capture","Enviar "+phone.info.capture)
        }
        LineItem {
            visible:!!phone.info.picker
            glyph:"folder";title:"Elegir y enviar un archivo"
            detail:"Selecciona un archivo de esta computadora"
            onClicked:Hub.act(["phone","pick",phone.device])
        }
        LineItem {
            glyph:"share";title:"Enviar archivo copiado"
            detail:"En Tanatl selecciona un archivo y pulsa Ctrl + C"
            onClicked:phone.request("copied")
        }
        LineItem {
            glyph:"clipboard";title:"Enviar portapapeles";detail:"Compartir su contenido actual"
            onClicked:phone.ask("clipboard","Enviar el contenido actual del portapapeles")
        }
        LineItem {
            glyph:"bell";title:"Encontrar mi teléfono";detail:"Hacer sonar el dispositivo vinculado"
            onClicked:phone.ask("ring","El teléfono emitirá un sonido.")
        }
        LineItem {
            visible:!!phone.info.tanatl;glyph:"phone";title:"Explorar con Tanatl"
            detail:"Acceso a archivos de KDE Connect";onClicked:phone.request("browse",[phone.device])
        }
    }
    LineItem {
        visible:!!phone.info.tanatl;glyph:"folder";title:"Abrir Tanatl";detail:"Para enlazar por QR, ve a Conectar celular"
        onClicked:Hub.launch(["tanatl"])
    }
    LineItem {
        visible:!!phone.selected && !!phone.info.pair;glyph:"link";title:"Administrar dispositivos"
        onClicked:Hub.launch(["kdeconnect-app"])
    }
}
