import QtQuick

Item {
    id: drawer
    required property var owner
    required property real u
    required property color gold
    required property color deep
    readonly property int cols: Math.max(2,Math.min(8,Math.floor((width+12*u)/Math.max(100,135*u))))
    readonly property int rows: Math.max(1,Math.min(5,Math.floor((tray.height+5*u)/Math.max(104,139*u))))
    readonly property real cellW:width/cols
    readonly property real cellH:tray.height/rows
    readonly property real iconSize: Math.min(88*u,cellW*.61,cellH*.60)
    readonly property real dockY: height-Math.max(49*u,height*.078)
    readonly property real pagerY: dockY-Math.max(75*u,height*.096)
    readonly property int dots: Math.min(owner.pages,Math.max(3,Math.min(9,Math.floor((width/u-135)/28))))
    readonly property int startingDot: Math.max(0,Math.min(owner.pages-dots,owner.page-Math.floor(dots/2)))
    property double lastWheel:0
    property double lastDelta:0
    property real wheelValue:0
    function focusQuery(){top.focusQuery()}
    function selectInput(){top.selectInput()}
    function clearInput(){top.clearInput()}
    function animatePage(direction){
        transition.stop()
        animated.x=direction*23*u
        animated.opacity=.43
        transition.start()
    }
    function wheel(dx,dy,pixels,phase){
        const now=Date.now()
        if(phase===Qt.ScrollMomentum)return
        const delta=Math.abs(dx)>Math.abs(dy)?dx:dy
        if(!delta)return
        if(phase===Qt.ScrollBegin || now-lastDelta>340 || wheelValue*delta<0)wheelValue=0
        lastDelta=now
        if(phase!==Qt.NoScrollPhase && now-lastWheel<230)return
        wheelValue+=delta
        if(Math.abs(wheelValue)>=(pixels?38:108)){
            owner.changePage(owner.page+(wheelValue<0?1:-1),false)
            lastWheel=now
            wheelValue=0
        }
    }
    TopBar {id:top; width:parent.width; owner:drawer.owner; u:drawer.u; gold:drawer.gold}
    Item {
        id:tray
        width:parent.width
        y:top.height+Math.max(6*u,drawer.height*.016)
        height:Math.max(70*u,drawer.pagerY-y-24*u)
        Item {
            id:animated
            width:parent.width;height:parent.height
            ParallelAnimation {
                id:transition
                NumberAnimation {target:animated;property:"x";to:0;duration:146;easing.type:Easing.OutCubic}
                NumberAnimation {target:animated;property:"opacity";to:1;duration:127}
            }
            Repeater {
                id:apps
                model:Math.max(0,owner.pageEnd-owner.pageStart)
                Tile {
                    required property int index
                    objectName:"app"+index
                    app:owner.results[index+owner.pageStart]||({name:""})
                    x:Math.round(index%drawer.cols*cellW+3*u)
                    y:Math.round(Math.floor(index/drawer.cols)*cellH+3*u)
                    width:Math.round(cellW-6*u);height:Math.round(cellH-6*u)
                    owner:drawer.owner;gold:drawer.gold;u:drawer.u
                    iconSize:drawer.iconSize
                    current:owner.picked===index+owner.pageStart && owner.dockIndex<0
                    pinned:!!app.key && owner.pinnedKeys.indexOf(app.key)>=0
                    onClicked:deck.launch(app.key)
                    onMenu:p=>owner.context(app,p)
                    onFavor:deck.togglePin(app.key)
                }
            }
        }
        Column {
            anchors.centerIn:parent
            visible: owner.results.length===0
            spacing:18*u
            Glyph {
                width:47*u;height:width;ink:drawer.gold;name:"search";weight:1.4
                anchors.horizontalCenter:parent.horizontalCenter
            }
            Caption {
                anchors.horizontalCenter:parent.horizontalCenter
                text:owner.tab===0?"Sin resultados":"Sin resultados en "+owner.tabs[owner.tab]
                color:"#fff4e6"
                font.pixelSize:21*u
                horizontalAlignment:Text.AlignHCenter
                width:drawer.width-26*u
            }
            Pill {
                anchors.horizontalCenter:parent.horizontalCenter
                u:drawer.u;gold:drawer.gold;selected:true
                text:owner.tab!==0 && owner.query.length?"Buscar en todas":"Ver todas las apps"
                onTriggered:owner.tab!==0 && owner.query.length?owner.chooseTab(0):owner.clearAll()
            }
        }
        MouseArea {
            z:-1;anchors.fill:parent;acceptedButtons: Qt.NoButton
            onWheel:e=>{
                const pixel=e.pixelDelta.x!==0||e.pixelDelta.y!==0
                const d=pixel?e.pixelDelta:e.angleDelta
                drawer.wheel(d.x,d.y,pixel,e.phase)
                e.accepted=true
            }
        }
        DragHandler {
            id:swipe
            target:null
            acceptedButtons:Qt.LeftButton
            dragThreshold: 18
            property real dist:0
            onTranslationChanged:if(active)dist=Math.abs(activeTranslation.x)>Math.abs(activeTranslation.y)?activeTranslation.x:activeTranslation.y
            onActiveChanged:{
                if(active)dist=0
                else if(Math.abs(dist)>46*drawer.u)owner.changePage(owner.page+(dist<0?1:-1),false)
            }
        }
    }
    Row {
        id:pager
        visible: owner.pages>1
        height:39*u;spacing:8*u
        anchors.horizontalCenter:parent.horizontalCenter
        y:drawer.pagerY-height/2
        Pill {
            objectName:"previous"
            gold:drawer.gold;u:drawer.u;flat:true
            enabled:owner.page>0;height:parent.height
            glyph:"back";hint:"Anterior"
            onTriggered:owner.changePage(owner.page-1,false)
        }
        Row {
            height:parent.height
            Repeater {
                model:drawer.dots
                Item {
                    required property int index
                    readonly property int target:drawer.startingDot+index
                    readonly property bool selected:owner.page===target
                    width:(selected?41:25)*u;height:parent.height
                    Accessible.role:Accessible.Button
                    Accessible.name:"Página "+(target+1)+" de "+owner.pages
                    Accessible.onPressAction:owner.changePage(target,false)
                    Rectangle {
                        anchors.centerIn:parent
                        width:selected?28*u:8*u;height:8*u;radius:height/2
                        color:selected||dot.containsMouse?drawer.gold:"#654f50"
                    }
                    MouseArea {
                        id:dot;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                        onClicked:owner.changePage(target,false)
                    }
                }
            }
        }
        Pill {
            objectName:"next"
            gold:drawer.gold;u:drawer.u;flat:true;height:parent.height
            enabled:owner.page<owner.pages-1;glyph:"forward";hint:"Siguiente"
            onTriggered:owner.changePage(owner.page+1,false)
        }
    }
    Rectangle {
        id:dock
        anchors.horizontalCenter:parent.horizontalCenter
        property int n:deck.favorites.length
        property real cell:Math.min(84*u,(parent.width-34*u)/Math.max(1,n))
        property real icon:Math.min(57*u,cell*.8)
        visible:n>0
        y:drawer.dockY-height/2
        height:Math.max(54*u,icon+26*u)
        width:strip.width+34*u
        radius:height/2
        border.color:Qt.alpha(drawer.gold,.25)
        gradient:Gradient {
            GradientStop {position:0;color:"#dc23171b"}
            GradientStop {position:1;color:"#f3130d11"}
        }
        Row {
            id:strip
            anchors.centerIn:parent
            Repeater {
                model:deck.favorites
                Tile {
                    required property var modelData
                    required property int index
                    objectName:"favorite"+index
                    owner:drawer.owner;gold:drawer.gold;u:drawer.u;small:true
                    width:dock.cell;height:dock.height-10*u
                    app:modelData
                    iconSize:dock.icon
                    current:owner.dockIndex===index
                    onClicked:deck.launch(app.key)
                    onMenu:p=>owner.context(app,p)
                    onFavor:deck.togglePin(app.key)
                    Rectangle {
                        visible:(parent.hovering || parent.current) && !owner.modal
                        width:nameLabel.implicitWidth+20*u;height:30*u
                        radius:10*u;anchors.horizontalCenter:parent.horizontalCenter
                        y:-height-7*u;color:"#391f20";border.color:Qt.alpha(gold,.32)
                        Caption {id:nameLabel;anchors.centerIn:parent;text:modelData.name;font.pixelSize:14*u}
                    }
                }
            }
        }
    }
    Caption {
        visible:deck.favorites.length===0
        width:parent.width;y:drawer.dockY-height/2
        font.pixelSize:15*u;color:"#cbbdbb";horizontalAlignment:Text.AlignHCenter
        text:"Clic derecho en una app para fijarla aquí"
    }
}
