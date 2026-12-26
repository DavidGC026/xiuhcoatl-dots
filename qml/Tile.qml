import QtQuick
Rectangle {
    id: tile
    required property var owner
    required property var app
    required property color gold
    required property real u
    required property real iconSize
    required property bool current
    property bool small:false
    property bool desktop:false
    property bool pinned: false
    property bool held:false
    property bool hovering: pointer.containsMouse && !owner.modal
    property real fontSize: Math.min(16.4*u,width/8.25)
    signal clicked()
    signal menu(point p)
    signal favor()
    radius: Math.min(width,height)*.165
    color: current ? Qt.alpha(gold,.097):hovering?Qt.alpha(gold,.059):"transparent"
    border.color: current ? Qt.alpha(gold,.78):hovering ? Qt.alpha(gold,.26):"transparent"
    border.width: current ? 1.4:1
    Accessible.role: Accessible.Button
    Accessible.name: app.name+(app.android?", Android":"")
    Accessible.description: app.fullName
    Accessible.onPressAction: clicked()
    Behavior on color { ColorAnimation {duration:90} }
    AppIcon {
        id: tileImage
        width:tile.iconSize;height:width
        x:Math.round((parent.width-width)/2)
        y:Math.round((parent.height-height-(small?0:fontSize*1.87))/2)
        info:tile.app
        scale: pointer.pressed?.925:tile.hovering||tile.current?1.058:1
        Behavior on scale {NumberAnimation {duration:119;easing.type:Easing.OutQuad}}
    }
    Caption {
        id: label
        style:tile.desktop?Text.Outline:Text.Normal
        styleColor:"#b80b080c"
        visible: !tile.small
        text: tile.app.name
        font.pixelSize: tile.fontSize
        font.weight: tile.current ? Font.DemiBold:Font.Medium
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignTop
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        maximumLineCount:2
        width: parent.width-6*u
        x:3*u;y:tileImage.y+tileImage.height+6*u
        color:tile.current?tile.gold:"#f9eee6"
    }
    Glyph {
        visible: tile.pinned && !tile.small
        width: Math.min(tile.width*.12,15*u);height:width
        x: tileImage.x+tileImage.width+2*u
        y: tileImage.y+2*u
        name:"pin";ink:gold;solid:true
    }
    MouseArea {
        id:pointer
        anchors.fill:parent
        cursorShape:Qt.PointingHandCursor
        hoverEnabled:true
        acceptedButtons: Qt.LeftButton|Qt.RightButton|Qt.MiddleButton
        pressAndHoldInterval:510
        onPressed: tile.held=false
        onPressAndHold: e=>{
            if(e.button===Qt.LeftButton){
                tile.held=true
                tile.menu(mapToItem(owner,e.x,e.y))
            }
        }
        onClicked:e=>{
            if(tile.held)return
            if(e.button===Qt.RightButton)tile.menu(mapToItem(owner,e.x,e.y))
            else if(e.button===Qt.MiddleButton)tile.favor()
            else tile.clicked()
        }
    }
}
