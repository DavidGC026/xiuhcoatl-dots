import QtQuick

Item {
    id: bar
    required property var owner
    required property real u
    required property color gold
    readonly property bool small: owner.compact
    readonly property real fieldHeight: 53*u
    readonly property real tabHeight: 39*u
    readonly property real at: small?63*u:owner.height*.066
    readonly property real ty: at+(small?59*u:owner.height*.079)
    readonly property real tabSize: Math.min(1,bar.width/(831*u))
    function focusQuery(){input.forceActiveFocus()}
    function selectInput(){focusQuery();input.selectAll()}
    function clearInput(){input.clear();focusQuery()}
    height:ty+tabHeight/2
    Row {
        visible: bar.small
        spacing: 8*u
        y:6*u
        Mark {ink:bar.gold;fire:owner.deep;width:22*u;height:width;anchors.verticalCenter:parent.verticalCenter}
        Caption {text:"DVG";font.family:"Orbitron";font.pixelSize:13*u;font.letterSpacing:u*2;anchors.verticalCenter:parent.verticalCenter}
        Caption {text:"XIUHCÓATL";font.family:"Orbitron";font.pixelSize:11*u;color:gold;font.letterSpacing:u*1.5;anchors.verticalCenter:parent.verticalCenter}
    }
    Caption {
        visible:bar.small
        anchors.right:parent.right;y:9*u
        text:Qt.formatTime(owner.now,"HH:mm")
        font.family:"Orbitron";font.pixelSize:14*u
    }
    Rectangle {
        id: field
        width:parent.width-controls.width-16*u
        height:bar.fieldHeight
        y:at-height/2
        radius:height/2
        color:"#aa1e161a"
        border.color:Qt.alpha(bar.gold,input.text.length?.74:.38)
        border.width:1.25
        Glyph {
            x:21*u;anchors.verticalCenter:parent.verticalCenter
            width:24*u;height:width;name:"search";ink:bar.gold
        }
        Caption {
            visible:!input.text.length && !input.preeditText.length
            x:input.x+3*u; height:parent.height
            width:input.width-3*u
            text:bar.small?"Buscar apps":"Buscar aplicaciones"
            font.pixelSize:18*u;font.weight:Font.Normal
            color:"#c9bcb9"
        }
        MouseArea {
            anchors.fill:parent;cursorShape:Qt.IBeamCursor
            onClicked:bar.focusQuery()
        }
        TextInput {
            id:input
            objectName:"search"
            x:57*u;height:parent.height;width:parent.width-x-48*u
            verticalAlignment:TextInput.AlignVCenter
            font.family:"Fira Sans";font.pixelSize:18*u
            color:"#fff6e8";selectionColor:bar.gold;selectedTextColor:"#100b0d"
            selectByMouse:true
            focus:true;clip:true
            maximumLength:170
            text:boot.query
            onTextChanged:owner.filter(text)
            Keys.priority:Keys.BeforeItem
            Keys.onPressed:e=>owner.key(e)
            cursorDelegate:Rectangle {width:1.8*u; height:22*u;color:bar.gold}
            Accessible.name:"Buscar aplicaciones"
        }
        Pill {
            objectName:"clear"
            visible:input.text.length>0
            height:37*u
            x:parent.width-width-9*u;y:(parent.height-height)/2
            u:bar.u;gold:bar.gold;flat:true
            glyph:"close";hint:"Borrar búsqueda"
            onTriggered:bar.clearInput()
        }
    }
    Row {
        id:controls;spacing:11*u
        anchors.right:parent.right
        y:at-height/2
        Pill {
            objectName:"personalize"
            glyph:"sliders";hint:"Personalizar Órbita"
            height:bar.fieldHeight
            gold:bar.gold;u:bar.u
            onTriggered:owner.openDesign()
        }
        Pill {
            objectName:"exit"
            glyph:"close";hint:"Cerrar"
            height:bar.fieldHeight
            gold:bar.gold;u:bar.u
            flat:true
            onTriggered:Qt.quit()
        }
    }
    Flickable {
        id:tabs
        width:parent.width
        y:ty-height/2;height:bar.tabHeight
        contentWidth:row.width;contentHeight:height
        interactive:contentWidth>width
        flickableDirection:Flickable.HorizontalFlick
        boundsBehavior:Flickable.StopAtBounds
        clip:true
        function reveal(){
            const b=buttons.itemAt(owner.tab)
            if(!b)return
            if(b.x<contentX)contentX=b.x
            if(b.x+b.width>contentX+width)contentX=b.x+b.width-width
        }
        Connections {target:bar.owner;function onTabChanged(){Qt.callLater(tabs.reveal)}}
        Component.onCompleted:Qt.callLater(tabs.reveal)
        Row {
            id:row
            spacing: Math.max(3*u,bar.width>875*u?11*u:6*u)
            Repeater {
                id:buttons;model:owner.tabs
                Pill {
                    required property int index
                    required property string modelData
                    objectName:"tab"+index
                    u:bar.u*Math.max(.89,bar.tabSize)
                    height:bar.tabHeight
                    text:modelData
                    size:16
                    glyph:index===0?"grid":index===5?"android":""
                    filledIcon:index===0||index===5
                    selected:owner.tab===index
                    flat:true
                    gold:bar.gold
                    onTriggered: owner.chooseTab(index)
                }
            }
        }
    }
    Caption {
        id:counter
        visible:bar.width>row.width+82*u
        anchors.right:parent.right
        anchors.rightMargin:7*u
        y:ty-height/2
        color:"#c7b4b0"
        font.pixelSize:14*u
        font.weight:Font.Normal
        text:owner.results.length+(owner.results.length===1?" app":" apps")
    }
}
