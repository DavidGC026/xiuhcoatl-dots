import QtQuick

Item {
    id: root
    width: boot.width; height: boot.height
    readonly property bool compact: width < 930 || width < height*1.16 || height < 586
    readonly property real frameWidth: Math.min(width,height*2.13)
    readonly property real u: Math.max(.72,Math.min(1.8,frameWidth/(compact?860:1510),height/(compact?780:930)))
    readonly property real railWidth: compact ? 0:Math.min(frameWidth*.328,height*.568)
    readonly property real gap: compact ? Math.min(width*.04,31*u):Math.min(frameWidth*.041,67*u)
    readonly property color gold: ["#ffd881","#ffca70","#72eaff","#66f7cb","#e6aaff"][deck.tint]
    readonly property color deep: ["#e31334","#ff4412","#145bfd","#009792","#7d24fb"][deck.tint]
    property date now: new Date()
    property int tab: boot.tab
    property string query: boot.query
    property var results: deck.matches(tab,query)
    property int picked: -1
    property int page: 0
    readonly property int perPage: grid.cols*grid.rows
    readonly property int pages: Math.max(1,Math.ceil(results.length/perPage))
    readonly property int pageStart: page*perPage
    readonly property int pageEnd: Math.min(pageStart+perPage,results.length)
    readonly property var tabs: ["Todas","Internet","Trabajo","Multimedia","Sistema","Android"]
    property var contextItem:null
    property real menuX: 0
    property real menuY: 0
    property bool design: boot.panel
    property bool modal: contextItem!==null || design
    property string message: ""
    property int dockIndex: -1
    readonly property var pinnedKeys:deck.favorites.map(app=>app.key)
    property bool ready: false
    property bool waiting: !deck.preview
    Timer { running: root.waiting;interval: 165; onTriggered: root.waiting=false }
    readonly property real offsetX: (width-frameWidth)/2
    readonly property bool hasFocus: picked>=pageStart && picked<pageEnd
    Timer {running: true; interval: 1000; repeat: true; onTriggered: root.now=new Date()}
    Timer {id: popupTimer; interval:2300;onTriggered: root.message=""}
    Connections {
        target: deck
        function onNotice(text){root.message=text;popupTimer.restart()}
        function onPinsChanged(){root.dockIndex=-1}
    }
    function refocus(){ if(!modal) grid.focusQuery() }
    function dismiss(){
        design=false;contextItem=null
        refocus()
    }
    function openDesign(){
        contextItem=null;design=true
        Qt.callLater(function(){if(personal.item)personal.item.takeFocus()})
    }
    function context(info,pos){
        if(!info)return
        design=false;menuX=pos.x;menuY=pos.y;contextItem=info
        Qt.callLater(function(){if(actions.item)actions.item.takeFocus()})
    }
    function keyboardContext(){
        const item=dockIndex>=0 ? deck.favorites[dockIndex] : results[hasFocus ? picked:pageStart]
        context(item,Qt.point(grid.x+grid.width*.45,grid.y+grid.height*.32))
    }
    function changePage(next,keyboard){
        next=Math.max(0,Math.min(next,pages-1))
        if(next===page)return
        const dir=next>page?1:-1
        page=next;picked=keyboard?pageStart:-1;dockIndex=-1
        grid.animatePage(dir)
    }
    function chooseTab(next){
        tab=(next+tabs.length)%tabs.length
        page=0;dockIndex=-1;picked=query.trim()?0:-1
        grid.focusQuery()
    }
    function filter(text){
        if(query===text)return
        query=text
        page=0;dockIndex=-1;picked=query.trim() ? 0:-1
    }
    function clearAll(){
        grid.clearInput()
        chooseTab(0)
    }
    function launch(){
        if(dockIndex<0 && !hasFocus && !query.trim())return
        const app=dockIndex>=0?deck.favorites[dockIndex]:results[hasFocus?picked:pageStart]
        if(app)deck.launch(app.key)
    }
    function key(ev){
        if(modal)return
        const code=ev.key
        const ctrl=(ev.modifiers & Qt.ControlModifier)!==0
        const alt=(ev.modifiers & Qt.AltModifier)!==0
        const shift=(ev.modifiers & Qt.ShiftModifier)!==0
        if((ev.modifiers & Qt.MetaModifier)!==0)return
        ev.accepted=true
        if(code===Qt.Key_Escape || code===Qt.Key_Back){Qt.quit();return}
        if(code===Qt.Key_Return||code===Qt.Key_Enter){launch();return}
        if(code===Qt.Key_Menu||(shift&&code===Qt.Key_F10)){keyboardContext();return}
        if(ctrl&&code===Qt.Key_Comma){openDesign();return}
        if(ctrl&&code===Qt.Key_P){
            const app=dockIndex>=0?deck.favorites[dockIndex]:results[hasFocus?picked:pageStart]
            if(app)deck.togglePin(app.key)
            return
        }
        if(ctrl&&code>=Qt.Key_1&&code<=Qt.Key_6){chooseTab(code-Qt.Key_1);return}
        if(code===Qt.Key_Backtab||code===Qt.Key_Tab){chooseTab(tab+(shift||code===Qt.Key_Backtab?-1:1));return}
        if(code===Qt.Key_PageDown || code===Qt.Key_PageUp){changePage(page+(code===Qt.Key_PageDown?1:-1),true);return}
        if(ctrl&&code===Qt.Key_L){grid.selectInput();return}
        if([Qt.Key_Left,Qt.Key_Right,Qt.Key_Up,Qt.Key_Down,Qt.Key_Home,Qt.Key_End].indexOf(code)<0||ctrl||shift||alt){
            ev.accepted=false
            return
        }
        if(query && (code===Qt.Key_Home || code===Qt.Key_End)){ev.accepted=false;return}
        if(!results.length)return
        if(code===Qt.Key_Home){picked=0;page=0;dockIndex=-1;return}
        if(code===Qt.Key_End){picked=results.length-1;page=pages-1;dockIndex=-1;return}
        const f=deck.favorites.length
        if(dockIndex>=0){
            if(code===Qt.Key_Up || code===Qt.Key_Down){
                picked=code===Qt.Key_Down?pageStart:Math.min(pageEnd-1,pageStart+Math.floor((pageEnd-1-pageStart)/grid.cols)*grid.cols+dockIndex)
                dockIndex=-1
            }else if(f)dockIndex=(dockIndex+(code===Qt.Key_Right?1:-1)+f)%f
            return
        }
        if(!hasFocus){
            if(code===Qt.Key_Up&&f)dockIndex=0
            else picked=code===Qt.Key_Left?pageEnd-1:pageStart
            return
        }
        const dv=code===Qt.Key_Down?grid.cols:code===Qt.Key_Up?-grid.cols:code===Qt.Key_Right?1:-1
        let next=picked+dv
        if(code===Qt.Key_Down && next>=pageEnd && f){dockIndex=Math.min(f-1,(picked-pageStart)%grid.cols);picked=-1;return}
        if(code===Qt.Key_Up && next<pageStart){picked=-1;return}
        next=Math.min(results.length-1,Math.max(0,next))
        if(next>=pageEnd || next<pageStart)changePage(Math.floor(next/perPage),true)
        picked=next
    }
    onPerPageChanged: if(ready){page=Math.min(pages-1,Math.floor(Math.max(0,picked)/perPage));dockIndex=-1}
    Component.onCompleted: {
        Qt.callLater(function(){ready=true;page=Math.min(boot.page,pages-1);if(query.trim())picked=pageStart})
        if(query.trim())picked=pageStart
        if(design)openDesign()
        else grid.focusQuery()
    }
    Backdrop {
        anchors.fill:parent
        cx: root.offsetX+(compact?frameWidth*.45:railWidth/2)
        cy: compact?0:parent.height*.454
        deep:root.deep; gold:root.gold;compact:root.compact
    }
    MouseArea {anchors.fill:parent; onClicked: Qt.quit()}
    Rail {
        id: rail; visible:!root.compact
        x:root.offsetX
        width:visible?railWidth:400*root.u;height:parent.height
        u:root.u;gold:root.gold;deep:root.deep;now:root.now;running:visible&&!root.modal&&!root.waiting
        onSettings: root.openDesign()
    }
    Rectangle {
        x: root.offsetX+railWidth
        visible: !root.compact
        y:parent.height*.032; height: parent.height-2*y
        width:1
        gradient:Gradient {
            GradientStop {position:0;color:"transparent"}
            GradientStop {position:.15;color:Qt.alpha(root.gold,.18)}
            GradientStop {position:.52;color:Qt.alpha(root.gold,.26)}
            GradientStop {position:.88;color:Qt.alpha(root.gold,.14)}
            GradientStop {position:1;color:"transparent"}
        }
    }
    Drawer {
        id:grid
        owner:root; u:root.u; gold:root.gold; deep:root.deep
        x:root.offsetX+railWidth+gap
        width:frameWidth-railWidth-gap*2
        height:parent.height
    }
    Rectangle {
        z:5;anchors.fill:parent
        visible:root.modal
        color:root.design?"#c5050409":"#8f050409"
        MouseArea {
            anchors.fill:parent;acceptedButtons: Qt.AllButtons;onClicked: root.dismiss()
            onWheel: e=>e.accepted=true
        }
    }
    Loader {
        id: actions
        z:6
        active:root.contextItem!==null
        x: Math.max(12,Math.min(parent.width-width-12,root.menuX))
        y: Math.max(12,Math.min(parent.height-height-12,root.menuY))
        sourceComponent: Component { ActionMenu {owner:root;u:root.u;gold:root.gold} }
    }
    Loader {
        id: personal
        z:6
        active:root.design
        anchors.centerIn:parent
        sourceComponent: Component { Design {owner:root;u:Math.min(root.u,(root.width-20)/490,(root.height-20)/654);gold:root.gold} }
    }
    Rectangle {
        z:10; anchors.horizontalCenter:parent.horizontalCenter
        y:parent.height-height-root.u*23
        width:Math.min(parent.width-30,msg.implicitWidth+48*root.u);height:msg.implicitHeight+24*root.u
        radius:height/2
        border.color:Qt.alpha(root.gold,.65);color:"#291b1b"
        visible:root.message.length>0
        Caption {id:msg;anchors.centerIn:parent; width:parent.width-30*root.u; horizontalAlignment:Text.AlignHCenter; text:root.message;color:root.gold;font.pixelSize:16*root.u}
    }
}
