// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

Column {
    id: page
    focus:true
    Component.onCompleted:page.forceActiveFocus()
    readonly property var radio:Hub.radio
    readonly property var target:radio.focusDevice
    readonly property bool pairing:radio.pairingPage
    readonly property bool managing:!!radio.managed
    readonly property int space:Math.min(845,Math.max(416,parent?.pageHeight ?? 680))
    readonly property bool compact:space<580 || width<426
    readonly property bool narrow:width<410
    readonly property bool available:!!radio.adapter && !radio.blocked
    readonly property color tone:!radio.powered ? Hub.muted :
        radio.scanning || radio.modal || managing && !target?.connected ? Hub.gold : "#85e4b0"
    spacing:compact?9:13
    function showDevices(d=null) {
        radio.manage(d)
        devices.clear()
        page.forceActiveFocus()
    }
    function discover() {
        devices.clear()
        radio.discover()
        page.forceActiveFocus()
    }
    Connections {
        target:page.radio
        function onModalChanged() { if (!page.radio.modal && page.visible) page.forceActiveFocus() }
    }
    Keys.onEscapePressed: {
        if (radio.modal) {
            if (radio.busy && radio.operation!=="pair") Hub.close()
            else radio.cancel()
        } else if (devices.query) devices.clear()
        else if (managing || pairing) showDevices()
        else Hub.close()
    }
    Keys.onPressed: event=>{
        if (devices.visible && event.key===Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
            devices.find()
            event.accepted=true
        }
    }
    Row {
        id:tabs
        width:parent.width;spacing:8;visible:page.available && page.radio.powered
        NetButton {
            width:Math.floor((tabs.width-power.width-16)*.56)
            text:page.narrow?"Equipos":"Gestionar dispositivos"
            glyph:page.narrow?"":"sliders"
            solid:!page.pairing;enabled:!page.radio.modal
            onClicked:page.showDevices()
        }
        NetButton {
            width:Math.ceil((tabs.width-power.width-16)*.44)
            text:"Emparejar";glyph:page.narrow?"":"plus"
            solid:page.pairing;enabled:!page.radio.modal
            onClicked:page.discover()
        }
        NetButton {
            id:power
            glyph:"power";active:true
            tip:"Apagar Bluetooth"
            enabled:!page.radio.modal
            onClicked:page.radio.power()
        }
    }
    Rectangle {
        id:hero
        width:parent.width;height:page.compact?138:174
        radius:21;border.color:Hub.line
        gradient:Gradient {
            orientation:Gradient.Horizontal
            GradientStop {position:0;color:Qt.tint(Hub.ink,Qt.alpha(Hub.red,.16))}
            GradientStop {position:.68;color:Qt.tint(Hub.ink,Qt.alpha(Hub.gold,.048))}
            GradientStop {position:1;color:Qt.tint(Hub.ink,Qt.alpha(Hub.gold,.022))}
        }
        RadioOrbit {
            id:orb
            width:Math.min(hero.height-12,hero.width*.36)
            x:page.narrow?2:7
            anchors.verticalCenter:parent.verticalCenter
            radio:page.radio
        }
        Column {
            x:orb.x+orb.width+(page.narrow?4:12)
            width:parent.width-x-10
            anchors.verticalCenter:parent.verticalCenter
            spacing:page.compact?4:7
            Row {
                spacing:7;width:parent.width
                Rectangle {width:8;height:8;radius:4;color:page.tone;anchors.verticalCenter:parent.verticalCenter}
                Caption {
                    width:parent.width-16;color:page.tone;font.pixelSize:14
                    text:{
                        const r=page.radio
                        if (!r.adapter) return "Sin adaptador"
                        if (r.blocked) return "Radio bloqueada"
                        if (r.busy) return r.status
                        if (!r.powered) return "Apagado"
                        if (r.scanning) return "Buscando equipos  ·  "+r.remaining+" s"
                        if (page.pairing) return "Emparejamiento"
                        if (page.managing) return page.target?.connected?"Conectado":page.target?.blocked?"Bloqueado":"Sin conexión"
                        const count=r.connected.length
                        return count ? count+(count===1?" equipo conectado":" equipos conectados") : "Bluetooth activo"
                    }
                }
            }
            Caption {
                width:parent.width;font.weight:Font.DemiBold;font.pixelSize:page.compact?20:24
                text:page.target?page.radio.name(page.target):!page.radio.powered?"Bluetooth":
                    page.pairing?"Equipos cercanos":"Sin conexiones"
            }
            Caption {
                width:parent.width;color:Hub.muted;font.pixelSize:14;font.weight:Font.Normal
                text: {
                    const r=page.radio
                    if (!r.adapter) return "Revisa el adaptador y BlueZ"
                    if (r.blocked) return "Revisa el modo avión"
                    if (!r.powered) return "Enciende para conectar"
                    if (r.selected || r.managed) return page.target?.address || ""
                    if (r.pairingPage) {
                        const n=r.nearby.length
                        return n+(n===1?" equipo disponible":" equipos disponibles")
                    }
                    const n=r.saved.length
                    if (!r.connected.length) return n ? n+(n===1?" equipo guardado":" equipos guardados") : "Agrega tu primer equipo"
                    return n ? n+(n===1?" guardado sin conexión":" guardados sin conexión") : "Todos los equipos conectados"
                }
            }
            Row {
                spacing:7
                visible:page.available && !page.radio.modal
                NetButton {
                    visible:!page.radio.powered
                    text:"Encender";glyph:"power";height:38;solid:true
                    onClicked:page.radio.power()
                }
                NetButton {
                    visible:page.radio.powered && page.pairing
                    text:page.radio.scanning?"Detener":page.narrow?"Buscar":"Buscar de nuevo"
                    glyph:page.radio.scanning?"stop":"radar"
                    height:38;solid:!page.radio.scanning;active:true
                    onClicked:if (page.radio.scanning) page.radio.stop(); else page.radio.scan()
                }
                NetButton {
                    visible:page.radio.powered && !page.pairing && !page.managing
                    text:page.target?"Ver detalles":page.narrow?"Buscar":"Buscar equipos"
                    glyph:page.target?"sliders":"radar";height:38;active:true
                    onClicked:if (page.target) page.showDevices(page.target); else page.discover()
                }
                NetButton {
                    visible:page.managing && !page.target?.blocked
                    text:page.target?.connected?"Desconectar":"Conectar"
                    glyph:page.narrow?"":"link";height:38;active:true;solid:!page.target?.connected
                    onClicked:page.radio.choose(page.target)
                }
                NetButton {
                    visible:page.managing;tip:"Volver a dispositivos"
                    text:page.narrow?"":"Volver";glyph:"back";height:38
                    onClicked:page.showDevices()
                }
            }
        }
    }
    RadioPrompt {
        visible:page.radio.modal
        width:parent.width
        radio:page.radio
    }
    RadioList {
        id:devices
        visible:page.radio.powered && !page.radio.modal && !page.managing
        width:parent.width
        height:Math.min(page.space-hero.height-page.spacing*2-tabs.height-(result.visible?result.height+page.spacing:0),44+Math.max(102,rowsHeight))
        radio:page.radio
        onInspect:device=>page.showDevices(device)
    }
    Column {
        width:parent.width;spacing:8
        visible:page.managing && !page.radio.modal
        component Option:LineItem {
            activeFocusOnTab:true
            Keys.onReturnPressed:clicked()
            Keys.onEnterPressed:clicked()
            Keys.onSpacePressed:clicked()
            border.color:activeFocus?Hub.pale:Qt.alpha(accent,active?.38:.18)
        }
        Option {
            title:"Cambiar nombre";glyph:"pencil"
            detail:"Solo en esta computadora"
            onClicked:page.radio.ask("rename",page.target)
        }
        Option {
            visible:!!page.target?.blocked
            title:"Desbloquear";glyph:"lock"
            detail:"Permitir conexiones de este equipo"
            onClicked:page.radio.ask("unblock",page.target)
        }
        Option {
            visible:!page.target?.blocked && page.radio.known(page.target)
            title:"Equipo de confianza";glyph:"shield"
            active:!!page.target?.trusted;toggle:true
            detail:active?"Puede volver a conectarse sin preguntar":"Pedir permiso para reconectar"
            onClicked:page.radio.ask(active?"untrust":"trust",page.target)
        }
        Option {
            title:"Olvidar equipo";glyph:"trash";warning:true
            detail:"Eliminar el emparejamiento guardado"
            onClicked:page.radio.ask("forget",page.target)
        }
    }
    Caption {
        id:result
        width:parent.width;wrapMode:Text.WordWrap
        visible:!page.radio.modal && !!page.radio.message
        color:page.radio.failure?"#ff98a5":"#85e4b0";font.pixelSize:14
        text:page.radio.message
    }
}
