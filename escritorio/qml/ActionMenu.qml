import QtQuick
Rectangle {
    id: contextPopup
    objectName:"appMenu"
    required property var owner
    required property real u
    required property color gold
    readonly property var item:owner.contextItem||({})
    readonly property bool pin: !!item.key && deck.pinned(item.key)
    readonly property bool link: !!item.key && deck.target.key===item.key
    readonly property bool home: !!item.key && deck.inHome(item.key)
    property int option:-1
    property bool choosing:false
    function swap(i){
        const current=deck.homeApps[i]
        if(!item.key||!current)return
        deck.replaceHome(current.key,item.key)
        owner.dismiss()
    }
    function takeFocus(){forceActiveFocus()}
    function run(i){
        const key=item.key
        if(!key)return
        if(i===0)deck.launch(key)
        else if(i===1)deck.togglePin(key)
        else if(i===3){
            if(!home&&deck.homeApps.length===6){
                choosing=true
                option=-1
                return
            }
            deck.toggleHome(key)
        }
        else deck.link(link?"":key)
        owner.dismiss()
    }
    width:Math.min((choosing?348:274)*u,owner.width-25)
    height:(choosing?316:263)*u; radius:23*u
    color:"#1b1217";border.color:Qt.alpha(gold,.47)
    focus:true
    Keys.onPressed:e=>{
        e.accepted=true
        if(choosing){
            if(e.key===Qt.Key_Escape||e.key===Qt.Key_Back){choosing=false;option=3}
            else if(e.key===Qt.Key_Right || e.key===Qt.Key_Tab)option=(option+1)%6
            else if(e.key===Qt.Key_Left || e.key===Qt.Key_Backtab)option=option<0?5:(option+5)%6
            else if(e.key===Qt.Key_Up || e.key===Qt.Key_Down)option=option<0?0:(option+3)%6
            else if(option>=0 && (e.key===Qt.Key_Return||e.key===Qt.Key_Enter||e.key===Qt.Key_Space))swap(option)
            return
        }
        if(e.key===Qt.Key_Escape||e.key===Qt.Key_Back)owner.dismiss()
        else if(e.key===Qt.Key_Down || e.key===Qt.Key_Tab)option=(option+1)%4
        else if(e.key===Qt.Key_Up || e.key===Qt.Key_Backtab)option=option<0?3:(option+3)%4
        else if(e.key===Qt.Key_Return||e.key===Qt.Key_Enter||e.key===Qt.Key_Space)run(Math.max(0,option))
    }
    MouseArea {anchors.fill:parent}
    AppIcon {
        anchors.left:parent.left;anchors.leftMargin:17*u
        y:14*u;width:43*u;height:width
        info:contextPopup.item
    }
    Column {
        x:70*u;y:17*u
        Caption {text:contextPopup.item.name||"";width:contextPopup.width-82*u;font.pixelSize:16*u}
        Caption {text:contextPopup.choosing?"Elige el acceso que quieres sustituir":contextPopup.item.android?"Android · Waydroid":"Linux  ·  "+owner.tabs[contextPopup.item.tab];width:contextPopup.width-82*u;color:gold;font.pixelSize:12.5*u}
    }
    Rectangle {x:14*u;y:67*u;width:parent.width-28*u;height:1;color:Qt.alpha(gold,.19)}
    Pill {
        id:returnButton
        visible:contextPopup.choosing
        objectName:"goBack"
        x:contextPopup.width-width-10*u;y:9*u
        u:contextPopup.u;gold:contextPopup.gold;flat:true;glyph:"back";hint:"Volver"
        onTriggered:{contextPopup.choosing=false;contextPopup.option=3}
    }
    Grid {
        visible:contextPopup.choosing
        y:80*u;x:9*u
        columns:3
        Repeater {
            model:contextPopup.choosing?deck.homeApps:[]
            Tile {
                required property int index
                required property var modelData
                objectName:"replace"+index
                width:(contextPopup.width-18*contextPopup.u)/3;height:111*u
                owner:contextPopup.owner;gold:contextPopup.gold;u:contextPopup.u
                iconSize:59*u
                current:contextPopup.option===index
                fontSize:Math.min(14.5*u,width/7.5)
                app:modelData
                onClicked:contextPopup.swap(index)
            }
        }
    }
    Column {
        visible:!contextPopup.choosing
        y:74*u;x:9*u
        Repeater {
            model:["Abrir",contextPopup.pin?"Quitar de favoritas":"Fijar en favoritas",contextPopup.link?"Desvincular de la esfera":"Vincular a la esfera",contextPopup.home?"Quitar de Inicio":"Poner en Inicio"]
            Rectangle {
                required property string modelData
                objectName:"action"+index
                required property int index
                width:contextPopup.width-18*u;height:45*u;radius:13*u
                color:area.containsMouse||contextPopup.option===index?Qt.alpha(contextPopup.gold,.109):"transparent"
                Glyph {x:12*u;anchors.verticalCenter:parent.verticalCenter;name:["arrow","pin","link","house"][index];ink:gold;width:19*u;height:width;solid:index===1 && contextPopup.pin}
                Caption {x:46*u;text:modelData;font.pixelSize:15.5*u;height:parent.height;width:parent.width-x-4*u}
                MouseArea {id:area;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:contextPopup.run(index)}
                Accessible.name:modelData;Accessible.role:Accessible.Button;Accessible.onPressAction:contextPopup.run(index)
            }
        }
    }
}
