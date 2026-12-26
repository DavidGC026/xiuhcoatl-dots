import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

Column {
    id:lists
    spacing:8
    readonly property bool clip:Hub.page==="clipboard"
    readonly property bool windows:Hub.page==="windows"
    property var values:[]
    property string query:""
    readonly property var filtered:values.filter(row=>(row.label+" "+row.keys).toLowerCase().includes(query))
    Process {
        id:entries
        command:lists.clip?["cliphist","list"]:[Hub.cli,"shortcuts"]
        running:!lists.windows
        stdout:StdioCollector {
            onStreamFinished:{
                if(lists.windows || !text.trim())return
                if (lists.clip) {
                    lists.values=text.trimEnd().split("\n").slice(0,100).map(line=>{
                        const i=line.indexOf("\t")
                        return {keys:line.slice(0,i),label:line.slice(i+1)}
                    }).filter(x=>/^[0-9]+$/.test(x.keys))
                } else {
                    try {lists.values=JSON.parse(text)}catch(e){lists.values=[]}
                }
            }
        }
    }
    Rectangle {
        width:parent.width;height:47;radius:16;color:"#1c1116";border.color:search.activeFocus?Hub.gold:Hub.line
        Glyph {name:"search";width:20;x:13;anchors.verticalCenter:parent.verticalCenter}
        Caption {
            visible:!search.text && !search.preeditText;x:45;anchors.verticalCenter:parent.verticalCenter
            text:lists.clip?"Buscar en el portapapeles":lists.windows?"Buscar ventanas":"Buscar un atajo"
            color:Hub.muted;font.weight:Font.Normal
        }
        TextInput {
            id:search;x:45;width:parent.width-63;anchors.verticalCenter:parent.verticalCenter
            color:Hub.pale;font.family:"Fira Sans";font.pixelSize:16;focus:true
            clip:true;selectionColor:"#98142e";selectByMouse:true
            onTextChanged:lists.query=text.trim().toLowerCase()
            onAccepted:{
                if(lists.clip && lists.filtered.length)Hub.act(["clip",lists.filtered[0].keys])
                if(lists.windows && tasks.count>0)tasks.itemAt(0).clicked()
            }
            Component.onCompleted:Qt.callLater(()=>forceActiveFocus())
        }
    }
    Repeater {
        id:tasks
        model:lists.windows?ToplevelManager.toplevels.values.filter(w=>(w.title+" "+w.appId).toLowerCase().includes(lists.query)):[]
        LineItem {
            required property var modelData
            glyph:"grid";title:modelData.title || modelData.appId;detail:modelData.appId
            active:modelData.activated
            onClicked:{modelData.activate();Hub.close()}
        }
    }
    Repeater {
        model:lists.windows?[]:lists.filtered
        delegate:Rectangle {
            id:entry
            required property var modelData
            width:lists.width;height:lists.clip?48:49;radius:13
            color:hover.containsMouse?Hub.soft:"#0fffd991"
            Caption {
                x:13;width:parent.width-(lists.clip?52:shortcut.width+30);anchors.verticalCenter:parent.verticalCenter
                text:entry.modelData.label;font.pixelSize:15;font.weight:Font.Normal
            }
            Caption {
                id:shortcut
                anchors.right:parent.right;anchors.rightMargin:12;anchors.verticalCenter:parent.verticalCenter
                text:lists.clip?"":entry.modelData.keys; color:Hub.gold;font.pixelSize:14
            }
            Glyph {visible:lists.clip;name:"clipboard";width:18;anchors.right:parent.right;anchors.rightMargin:14;anchors.verticalCenter:parent.verticalCenter}
            MouseArea {
                id:hover;anchors.fill:parent;hoverEnabled:true;enabled:lists.clip
                cursorShape:Qt.PointingHandCursor
                onClicked:Hub.act(["clip",entry.modelData.keys])
            }
        }
    }
    Caption {
        visible:lists.windows?tasks.count===0:!entries.running && !lists.filtered.length
        text:lists.query?"Sin resultados":lists.clip?"El historial está vacío":lists.windows?"Sin ventanas abiertas":"Sin atajos"
        width:parent.width;height:70;horizontalAlignment:Text.AlignHCenter;color:Hub.muted
    }
}
