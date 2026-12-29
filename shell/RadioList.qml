// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC

Item {
    id: list
    required property var radio
    signal inspect(var device)
    readonly property string query: fold(search.text.trim())
    readonly property bool narrow: width<384
    readonly property var matches: radio.sorted.filter(d=>!query || fold(radio.name(d)).includes(query))
    readonly property real rowsHeight: rows.contentHeight
    function fold(s) { return s.toLocaleLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g,"") }
    function find() { search.forceActiveFocus(); search.selectAll() }
    function clear() { search.clear() }
    function pick(i) {
        if (i>=0 && i<catalog.count) {
            const d=catalog.get(i).device
            if (radio.pairingPage) radio.choose(d)
            else inspect(d)
        }
    }
    function group(d) { return d?.connected?"Conectados":d?.blocked?"Bloqueados":radio.known(d)?"Guardados":"Disponibles" }

    // Conserva los delegados de los equipos que ya estaban a la vista. Un
    // anuncio nuevo no debe cambiar el objetivo de un clic o de la tecla Intro.
    ListModel { id:catalog }
    function sync() {
        const keep=new Set(matches)
        for (let i=catalog.count-1;i>=0;--i)
            if (!keep.has(catalog.get(i).device)) catalog.remove(i)
        for (let i=0;i<matches.length;++i) {
            const d=matches[i]
            const title=group(d)
            let old=i
            while (old<catalog.count && catalog.get(old).device!==d) ++old
            if (old===catalog.count) catalog.insert(i,{device:d,category:title})
            else {
                if (old!==i) catalog.move(old,i,1)
                if (catalog.get(i).category!==title) catalog.setProperty(i,"category",title)
            }
        }
    }
    onMatchesChanged:sync()
    Component.onCompleted:sync()
    onQueryChanged:{ rows.currentIndex=-1;rows.positionViewAtBeginning() }
    Rectangle {
        id:filterBox
        width:parent.width;height:44;radius:14
        color:Qt.alpha(Hub.gold,.04);border.color:search.activeFocus?Hub.gold:Hub.line
        Glyph {x:13;anchors.verticalCenter:parent.verticalCenter;name:"search";width:20;ink:Hub.gold}
        QQC.TextField {
            id:search
            x:40;width:parent.width-x-42;height:parent.height
            placeholderText:"Filtrar dispositivos"
            background:null;padding:0;color:Hub.pale;placeholderTextColor:Hub.muted
            font.family:"Fira Sans";font.pixelSize:16
            selectByMouse:true;maximumLength:128
            selectionColor:Hub.gold;selectedTextColor:Hub.ink
            Accessible.name:placeholderText
            onAccepted:list.pick(0)
            Keys.onDownPressed: if (rows.count) { rows.currentIndex=0; rows.forceActiveFocus() }
        }
        NetButton {
            anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
            visible:!!search.text;tip:"Limpiar filtro";plain:true
            glyph:"close";onClicked:{search.clear();search.forceActiveFocus()}
        }
    }
    ListView {
        id:rows
        y:filterBox.height
        width:parent.width;height:Math.max(0,parent.height-y)
        clip:true;spacing:4
        boundsBehavior:Flickable.StopAtBounds
        model:catalog
        currentIndex:-1;activeFocusOnTab:count>0
        onActiveFocusChanged:if (activeFocus && currentIndex<0 && count>0) currentIndex=0
        Keys.onReturnPressed:list.pick(currentIndex)
        Keys.onEnterPressed:list.pick(currentIndex)
        Keys.onSpacePressed:list.pick(currentIndex)
        Keys.onDeletePressed: {
            const d=currentItem?.device
            if (d && list.radio.known(d)) list.radio.ask("forget",d)
        }
        Keys.onUpPressed:event=>{
            if (currentIndex<=0) list.find()
            else event.accepted=false
        }
        QQC.ScrollBar.vertical: QQC.ScrollBar {policy:rows.contentHeight>rows.height?QQC.ScrollBar.AsNeeded:QQC.ScrollBar.AlwaysOff}
        section.property:"category"
        section.delegate:Caption {
            required property string section
            leftPadding:4;height:35;font.pixelSize:15;color:Hub.gold
            text:section
        }
        delegate:Rectangle {
            id:tile
            required property var device
            required property int index
            readonly property bool linked: !!device?.connected
            readonly property bool known:list.radio.known(device)
            readonly property int power:list.radio.level(device)
            readonly property string action:linked?"Desconectar":device?.blocked?"Detalles":known?"Conectar":"Emparejar"
            readonly property bool highlighted:hit.containsMouse || (ListView.isCurrentItem && rows.activeFocus)
            width:rows.width-(rows.contentHeight>rows.height?9:0);height:65;radius:15
            color:highlighted?Hub.soft:linked?Qt.alpha(Hub.gold,.06):"#09fff4de"
            border.color:highlighted?Hub.gold:linked?Hub.line:"transparent"
            Accessible.role:Accessible.Button
            Accessible.name:list.radio.name(device)+" · "+(list.radio.pairingPage?action:"Detalles")
            Accessible.onPressAction:list.pick(tile.index)
            HintArea {
                id:hit
                onClicked:list.pick(tile.index)
                tip:title.truncated?list.radio.name(tile.device):""
            }
            Rectangle {
                x:11;width:40;height:40;radius:14
                anchors.verticalCenter:parent.verticalCenter
                color:Qt.alpha(Hub.gold,tile.linked?.16:.07)
                Glyph {anchors.centerIn:parent;width:23;ink:Hub.gold;name:list.radio.glyph(tile.device)}
                Rectangle {
                    visible:tile.linked
                    anchors.right:parent.right;anchors.bottom:parent.bottom
                    width:10;height:10;radius:5;border.color:Hub.ink;border.width:1;color:"#85e4b0"
                }
            }
            Column {
                x:62;width:Math.max(12,actions.x-x-6);spacing:3
                anchors.verticalCenter:parent.verticalCenter
                Caption {id:title;width:parent.width;text:list.radio.name(tile.device);font.pixelSize:17}
                Row {
                    width:parent.width;spacing:6
                    Glyph {
                        visible:tile.power>=0
                        name:"battery";width:18;ink:tile.power<=15?"#ff98a5":Hub.gold
                        batteryLevel:tile.power
                        anchors.verticalCenter:parent.verticalCenter
                    }
                    Caption {
                        font.pixelSize:13;color:tile.linked?Hub.gold:Hub.muted
                        width:parent.width-(tile.power>=0?24:0)
                        text:tile.power>=0?tile.power+" % de batería":tile.linked?"Conectado":tile.device?.blocked?
                            "Bloqueado":tile.known?"Sin conexión":tile.device?.address || "Disponible"
                    }
                }
            }
            Row {
                id:actions
                anchors.right:parent.right;anchors.rightMargin:10;anchors.verticalCenter:parent.verticalCenter
                spacing:5
                NetButton {
                    text:list.narrow?"":tile.action
                    tip:tile.action+" · "+list.radio.name(tile.device)
                    glyph:list.narrow?(tile.linked?"close":tile.known?"link":"plus"):""
                    height:35;size:14;pad:10;icon:17
                    active:!tile.linked
                    activeFocusOnTab:false
                    onClicked:if (tile.device?.blocked) list.inspect(tile.device); else list.radio.choose(tile.device)
                }
                NetButton {
                    visible:!list.radio.pairingPage
                    glyph:"sliders";icon:17;height:35;plain:true
                    tip:"Gestionar "+list.radio.name(tile.device)
                    onClicked:list.inspect(tile.device)
                }
            }
        }
    }
    Column {
        visible:!rows.count
        anchors.centerIn:rows
        width:parent.width-20;spacing:6
        Glyph {name:"radar";width:29;ink:Hub.gold;anchors.horizontalCenter:parent.horizontalCenter}
        Caption {
            width:parent.width;horizontalAlignment:Text.AlignHCenter
            text:list.query?"Sin resultados":list.radio.scanning?"Buscando equipos…":list.radio.pairingPage?"Sin equipos cercanos":"Sin equipos guardados"
        }
        Caption {
            width:parent.width;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.WordWrap
            font.pixelSize:14;color:Hub.muted
            text:list.query?"Prueba con otro nombre.":list.radio.pairingPage?"Pon el equipo en modo de emparejamiento.":"Pulsa Emparejar para agregar un equipo."
        }
    }
}
