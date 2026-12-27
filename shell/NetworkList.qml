// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC
import Quickshell.Networking

Item {
    id: networks
    required property var netModel
    function searchable(text) {
        return text.toLocaleLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g,"")
    }
    readonly property string query: searchable(search.text.trim())
    readonly property var matches: netModel.nearby.filter(n => !!n &&
        (!query || searchable(n.name).includes(query)))
    // Los avisos de NetworkManager llegan por tandas. Conserva cada objeto
    // para que ListView mantenga la selección y el desplazamiento al actualizar.
    ListModel { id: catalog }
    function sync() {
        const keep = new Set(matches)
        for (let i=catalog.count-1; i>=0; --i)
            if (!keep.has(catalog.get(i).network)) catalog.remove(i)
        for (let i=0; i<matches.length; ++i) {
            const n=matches[i]
            if (i<catalog.count && catalog.get(i).network===n) continue
            let old=i+1
            while (old<catalog.count && catalog.get(old).network!==n) ++old
            if (old<catalog.count) catalog.move(old,i,1)
            else catalog.insert(i,{network:n})
        }
    }
    onMatchesChanged: sync()
    Component.onCompleted: sync()
    function clear() { search.clear() }
    function find() { search.forceActiveFocus(); search.selectAll() }
    function pick(index) {
        if (index >= 0 && index < catalog.count) netModel.choose(catalog.get(index).network)
    }
    onQueryChanged: { rows.currentIndex = -1; rows.positionViewAtBeginning() }
    Row {
        id: tools
        width:parent.width; spacing:9
        Rectangle {
            width:parent.width-scan.width-parent.spacing; height:44; radius:14
            color:Qt.alpha(Hub.gold,.04)
            border.color:search.activeFocus?Hub.gold:Hub.line
            Glyph {x:13;anchors.verticalCenter:parent.verticalCenter;name:"search";width:20;ink:Hub.gold}
            QQC.TextField {
                id:search
                x:40; width:parent.width-x-42; height:parent.height
                placeholderText:"Buscar una red"
                background: null
                padding:0; color:Hub.pale; placeholderTextColor:Hub.muted
                font.family:"Fira Sans";font.pixelSize:16
                selectByMouse:true; maximumLength:128
                selectionColor:Hub.gold; selectedTextColor:Hub.ink
                Accessible.name:"Buscar una red"
                onAccepted:networks.pick(0)
                Keys.onDownPressed:if (rows.count) { rows.currentIndex=0; rows.forceActiveFocus() }
            }
            NetButton {
                anchors.right:parent.right; anchors.verticalCenter:parent.verticalCenter
                visible:!!search.text; tip:"Limpiar búsqueda"; plain:true
                glyph:"close";onClicked:{ search.clear(); search.forceActiveFocus() }
            }
        }
        NetButton {
            id:scan
            tip:"Actualizar redes cercanas";glyph:"restart"
            height:44; active:networks.netModel.refreshing
            enabled:!networks.netModel.refreshing && !networks.netModel.changing
            onClicked:networks.netModel.refresh()
        }
    }
    Caption {
        id:heading
        x:4; y:tools.height+11; height:23; width:parent.width-8
        color:!networks.netModel.message ? Hub.gold : networks.netModel.failure ? "#ff98a5" : "#85e4b0"
        font.pixelSize:15
        text:networks.netModel.message || (networks.netModel.refreshing ? "Buscando redes…" :
            (networks.query ? "Resultados" : "Redes cercanas")+"  ·  "+rows.count)
    }
    ListView {
        id:rows
        x:0;y:heading.y+heading.height+6
        width:parent.width; height:parent.height-y
        clip:true; spacing:3
        boundsBehavior:Flickable.StopAtBounds
        model:catalog
        currentIndex:-1;activeFocusOnTab:count>0
        onActiveFocusChanged: if (activeFocus && currentIndex<0 && count>0) currentIndex=0
        Keys.onReturnPressed:networks.pick(currentIndex)
        Keys.onEnterPressed:networks.pick(currentIndex)
        Keys.onSpacePressed:networks.pick(currentIndex)
        Keys.onUpPressed:event=>{
            if (currentIndex<=0) networks.find()
            else event.accepted=false
        }
        QQC.ScrollBar.vertical:QQC.ScrollBar {policy:rows.contentHeight>rows.height?QQC.ScrollBar.AsNeeded:QQC.ScrollBar.AlwaysOff}
        delegate:Rectangle {
            id:entry
            required property var network
            readonly property int strength: network ? networks.netModel.percent(network) : 0
            readonly property bool selected:ListView.isCurrentItem && rows.activeFocus
            width:rows.width-8;height:61;radius:14
            enabled:!!network && !network.stateChanging && !networks.netModel.changing
            color:Qt.alpha(Hub.gold,hit.pressed?.17:hit.containsMouse || selected?.10:.028)
            border.color:selected?Hub.gold:hit.containsMouse?Hub.line:"transparent"
            Behavior on color { ColorAnimation {duration:110} }
            Accessible.role:Accessible.Button
            Accessible.name:title.text+", "+description.text+", señal del "+strength+" %"
            Accessible.onPressAction:if (enabled) networks.netModel.choose(network)
            Row {
                id:bars
                x:14; height:20; spacing:3; anchors.verticalCenter:parent.verticalCenter
                Repeater {
                    model:4
                    Rectangle {
                        required property int index
                        anchors.bottom:parent.bottom
                        width:4; radius:2; height:5+5*index
                        color:Qt.alpha(Hub.gold,entry.strength>index*25?1:.2)
                    }
                }
            }
            Column {
                x:bars.x+bars.width+14;width:parent.width-x-94
                anchors.verticalCenter:parent.verticalCenter; spacing:2
                Caption {id:title;width:parent.width;text:entry.network?.name || "";font.pixelSize:16}
                Caption {
                    id:description;width:parent.width;font.pixelSize:13;font.weight:Font.Normal
                    text:entry.network?.stateChanging?"Conectando…":networks.netModel.label(entry.network)
                    color:entry.network?.known ? Hub.gold : Hub.muted
                }
            }
            Caption {
                anchors.right:arrow.left; anchors.rightMargin:11
                anchors.verticalCenter:parent.verticalCenter
                font.pixelSize:14;color:Hub.muted
                text:entry.strength+"%"
            }
            Glyph {
                id:arrow;anchors.right:parent.right; anchors.rightMargin:12
                anchors.verticalCenter:parent.verticalCenter;width:17
                ink:hit.containsMouse||entry.selected?Hub.gold:Hub.muted
                name:hit.containsMouse||entry.selected?"forward":entry.network?.security===WifiSecurityType.Open?"forward":"lock"
            }
            MouseArea {
                id:hit;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                property var pressedNetwork:null
                onPressed:pressedNetwork=entry.network
                onClicked:if(pressedNetwork===entry.network)networks.netModel.choose(entry.network)
            }
        }
        Caption {
            visible:rows.count===0
            width:parent.width-18; anchors.centerIn:parent
            horizontalAlignment:Text.AlignHCenter;font.pixelSize:15;color:Hub.muted; wrapMode:Text.WordWrap
            text:networks.query?"No hay redes que coincidan.":networks.netModel.refreshing?
                 "Buscando señales Wi-Fi…":"Aún no hay redes visibles. Pulsa actualizar para buscar de nuevo."
        }
    }
}
