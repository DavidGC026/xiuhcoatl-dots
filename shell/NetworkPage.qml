// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC
import Quickshell.Networking

Column {
    id: page
    Component.onCompleted:page.forceActiveFocus()
    property alias service: net.service
    readonly property int space: Math.min(840, Math.max(449, parent?.pageHeight ?? 710))
    readonly property bool compact: space < 595 || width < 420
    readonly property bool narrow: width < 380
    readonly property bool showList: net.canScan && net.wireless
    readonly property bool showForm: !!net.pane || net.busy
    readonly property color stateColor: !net.linked ? Hub.muted : net.limited ? Hub.gold : "#85e4b0"
    spacing: compact ? 9 : 13
    function settings() { if (!Hub.lab) Hub.launch(["kcmshell6","kcm_networkmanagement"]) }
    Keys.onEscapePressed: {
        if (showForm && !net.busy) net.reset()
        else if (nearby.query && nearby.visible) nearby.clear()
        else Hub.close()
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier) && nearby.visible) {
            nearby.find(); event.accepted = true
        }
    }
    NetworkModel { id: net }
    Row {
        id: tabs
        width: parent.width
        spacing: 8
        NetButton {
            width: Math.floor((tabs.width-16-config.width)/2)
            text: "Wi-Fi"; glyph: "wifi"; solid: net.wireless
            enabled: !net.busy
            onClicked: net.selectTab(0)
        }
        NetButton {
            width: Math.floor((tabs.width-16-config.width)/2)
            text: "Ethernet"; glyph: page.narrow ? "" : "ethernet"; solid: !net.wireless
            enabled: !net.busy
            onClicked: net.selectTab(1)
        }
        NetButton {
            id: config
            tip: "Editar conexiones, VPN y redes ocultas"; glyph: "sliders"
            enabled: !net.busy
            onClicked: page.settings()
        }
    }
    Rectangle {
        id: hero
        width: parent.width
        height: page.compact ? 138 : 174
        radius: 21
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop {position: 0; color: Qt.tint(Hub.ink,Qt.alpha(Hub.red,.13))}
            GradientStop {position: .7; color: Qt.tint(Hub.ink,Qt.alpha(Hub.gold,.055))}
            GradientStop {position: 1; color: Qt.tint(Hub.ink,Qt.alpha(Hub.gold,.027))}
        }
        border.color: Hub.line
        SignalOrbit {
            id: orb
            width: Math.min(hero.height-12,hero.width*.36)
            x: page.narrow ? 2 : 7
            anchors.verticalCenter: parent.verticalCenter
            wireless: net.wireless; powered: net.canScan
            online: net.linked; strength: net.strength
            speed: net.cable?.linkSpeed || 0
            busy: net.busy || net.refreshing || net.changing
        }
        Column {
            x: orb.x + orb.width + (page.narrow ? 3 : 12)
            width: parent.width-x-12
            anchors.verticalCenter: parent.verticalCenter
            spacing: page.compact ? 4 : 7
            Row {
                width: parent.width; spacing: 7
                Rectangle {width:8; height:8; radius:4; color:page.stateColor; anchors.verticalCenter:parent.verticalCenter}
                Caption {width:parent.width-16; text:net.status; font.pixelSize:14; color:page.stateColor}
            }
            Caption {
                width:parent.width; font.weight:Font.DemiBold; font.pixelSize:page.compact?20:24
                text: net.current?.name || (net.wireless ? "Wi-Fi" : "Ethernet")
            }
            Caption {
                width:parent.width; color:Hub.muted; font.pixelSize:14; font.weight:Font.Normal
                text: {
                    if (!net.available) return "Revisa NetworkManager"
                    if (!net.adapter) return "No se detectó la interfaz"
                    if (!net.linked) return net.adapter.name
                    const kind=net.wireless ? net.security(net.current) : net.cable.linkSpeed ? net.cable.linkSpeed+" Mb/s" : ""
                    return [kind, page.narrow ? "" : net.band, net.ip || net.adapter.name].filter(Boolean).join("  ·  ")
                }
            }
            Row {
                spacing:8
                visible: !page.showForm
                NetButton {
                    visible: net.linked || (!net.wireless && !!net.cable?.network)
                    text: net.linked ? "Desconectar" : "Conectar"
                    icon:16; size:14; pad:12; height:page.compact?34:39
                    glyph: page.narrow ? "" : "link"
                    enabled: !net.changing && !net.hotspot
                    onClicked: net.choose(net.current || net.cable?.network)
                }
                NetButton {
                    visible: net.wireless && !!net.radio && !net.hotspot
                    enabled: net.hardware && !net.changing
                    active: net.powered; solid: !net.powered && net.hardware
                    text: net.linked && page.width<455 ? "" : tip
                    glyph: "power"; icon:16; size:14; pad:10; height:page.compact?34:39
                    tip: net.powered ? "Apagar Wi-Fi" : "Encender Wi-Fi"
                    onClicked: net.turnRadio()
                }
            }
        }
    }
    Caption {
        id: feedback
        width: parent.width
        visible: !!net.message && !page.showForm && !page.showList
        text: net.message; wrapMode: Text.WordWrap; font.pixelSize: 14
        color: net.failure ? "#ff98a5" : "#85e4b0"
        Accessible.role: Accessible.AlertMessage
    }
    NetworkPrompt {
        id: form
        width: parent.width
        visible: page.showForm
        netModel: net
        onAdvanced: page.settings()
    }
    NetworkList {
        id: nearby
        width: parent.width
        visible: page.showList && !page.showForm
        readonly property int room: page.space-tabs.height-hero.height-2*page.spacing
        height: 81+64*Math.max(2,Math.min(Math.floor((room-81)/64),Math.max(3,net.nearby.length)))
        netModel: net
    }
    Column {
        width: parent.width
        spacing: 10
        visible: !page.showList && !page.showForm
        Caption {
            width: parent.width; wrapMode:Text.WordWrap
            font.pixelSize: 15; color: Hub.muted
            text: {
                if (!net.available) return "NetworkManager no responde. Revisa el servicio de red."
                if (!net.adapter) return net.wireless ? "Conecta un adaptador Wi-Fi para buscar redes." :
                                                         "No se encontró un adaptador Ethernet disponible."
                if (!net.wireless) return !net.cable.hasLink ? "Conecta un cable de red para usar Ethernet." :
                    net.linked ? "La velocidad indica la capacidad del enlace por cable." : "El cable está conectado."
                if (net.hotspot) return "Tu equipo comparte la conexión mediante un punto de acceso."
                if (!net.hardware) return "Activa la conexión inalámbrica con la tecla o el interruptor de tu equipo."
                return "Enciende el Wi-Fi para ver las redes cercanas."
            }
        }
        NetButton {
            text: "Editar conexiones"; glyph:"sliders"
            onClicked: page.settings()
        }
    }
}
