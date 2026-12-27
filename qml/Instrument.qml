import QtQuick

Rectangle {
    id: card
    required property string title
    required property string glyph
    required property string detail
    required property int value
    required property string shortcut
    required property string destination
    required property real u
    required property color gold
    required property color deep
    readonly property bool enabledLink:deck.available(shortcut)
    property bool over: hit.containsMouse && enabledLink
    signal menuRequested()
    Accessible.role: Accessible.Button
    Accessible.name:title+", "+detail+(enabledLink?", abrir "+destination:"")
    Accessible.onPressAction: if(enabledLink)deck.launch(shortcut)
    radius:25*u
    border.width:1.4*u
    border.color: Qt.alpha(gold,over?.85:.42)
    gradient:Gradient {
        orientation:Gradient.Horizontal
        GradientStop {position:0;color:Qt.tint(Qt.alpha("#120d10",deck.appearance.alpha ?? .93),Qt.alpha(card.deep,card.over?.13:.032))}
        GradientStop {position:1;color:Qt.alpha("#0f0b0d",Math.max(.60,(deck.appearance.alpha ?? .97)-.12))}
    }
    scale:hit.pressed?.981:over?1.018:1
    Behavior on scale {NumberAnimation{duration:135;easing.type:Easing.OutCubic}}
    Glyph {
        x:22*u;y:20*u
        name:card.glyph;ink:gold;width:25*u;height:width;weight:1.55
    }
    Caption {
        x:57*u;y:20*u;height:25*u
        font.pixelSize:19*u
        text:card.title
    }
    Glyph {
        visible:card.enabledLink
        x:parent.width-width-21*u;y:22*u
        width:20*u;height:width;name:"arrow";ink:card.gold
        opacity:over?1:.65
    }
    Row {
        id: readout
        x:21*u;y:49*u;spacing:4*u
        Caption {
            text:value>=0?value:"—"
            font.family:"Orbitron";font.pixelSize:39*u;font.weight:Font.Medium
            color:"#fff4dd"
        }
        Caption {
            text:"%";font.family:"Orbitron";font.pixelSize:19*u
            anchors.bottom:parent.bottom;anchors.bottomMargin:5*u
            color:card.gold
        }
    }
    Caption {
        width:parent.width-readout.width-56*u
        x:readout.x+readout.width+12*u
        horizontalAlignment:Text.AlignRight
        y:71*u
        color:over?gold:"#d6c6c2"
        font.weight:Font.Normal;font.pixelSize:16*u
        text:over?"Abrir "+card.destination:card.detail
    }
    Row {
        x:23*u;y:108*u
        width:parent.width-46*u
        spacing:2.4*u
        Repeater {
            model:48
            Rectangle {
                required property int index
                height:8*u
                width:(parent.width-parent.spacing*47)/48
                radius:1.5*u
                color:index < Math.round(card.value*.48)?Qt.tint(card.gold,Qt.alpha(card.deep,Math.pow(index/47,1.36))):"#483136"
            }
        }
    }
    MouseArea {
        id:hit
        anchors.fill:parent
        enabled:card.enabledLink
        hoverEnabled:true
        cursorShape:Qt.PointingHandCursor
        acceptedButtons:Qt.LeftButton|Qt.RightButton
        onClicked:e=>e.button===Qt.LeftButton?deck.launch(card.shortcut):card.menuRequested()
    }
}
