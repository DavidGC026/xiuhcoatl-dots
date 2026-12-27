import QtQuick

Rectangle {
    id: panel
    objectName:"settingsPanel"
    required property var owner
    required property real u
    required property color gold
    readonly property var tones:["#e31334","#ff5019","#1362ff","#009b8a","#7d23ff"]
    readonly property var lights:["#ffd881","#ffca70","#72eaff","#66f7cb","#e6aaff"]
    readonly property bool low:deck.appearance.rest!==false && deck.meters.battery>=0 && deck.meters.battery<=18 && !deck.meters.plugged
    property int option: -1
    function takeFocus(){forceActiveFocus()}
    function select(i){
        if(i<3)deck.configure(i,deck.tint,deck.moving,deck.themed)
        else if(i<8)deck.configure(deck.shape,i-3,deck.moving,deck.themed)
        else if(i===8)deck.configure(deck.shape,deck.tint,!deck.moving,deck.themed)
        else if(i===9)deck.configure(deck.shape,deck.tint,deck.moving,!deck.themed)
        else owner.dismiss()
    }
    focus:true
    color:"#170f14";border.color:Qt.alpha(gold,.41)
    radius:30*u
    width:490*u;height:654*u
    Keys.onPressed:e=>{
        e.accepted=true
        if(e.key===Qt.Key_Escape||e.key===Qt.Key_Back)owner.dismiss()
        else if([Qt.Key_Tab,Qt.Key_Down,Qt.Key_Right].indexOf(e.key)>=0)option=(option+1)%11
        else if([Qt.Key_Backtab,Qt.Key_Up,Qt.Key_Left].indexOf(e.key)>=0)option=option<0?10:(option+10)%11
        else if([Qt.Key_Space,Qt.Key_Return,Qt.Key_Enter].indexOf(e.key)>=0)select(option>=0?option:10)
    }
    MouseArea {anchors.fill:parent}
    Mark {x:26*u;y:27*u;ink:gold;fire:owner.deep;width:26*u;height:width}
    Caption {
        text:"Personalizar Órbita";x:65*u;y:23*u
        font.weight:Font.DemiBold;font.pixelSize:25*u
    }
    Pill {
        x:parent.width-width-16*u;y:17*u
        hint:"Cerrar";glyph:"close";flat:true;u:panel.u;gold:panel.gold
        onTriggered:owner.dismiss()
    }
    Repeater {
        model:["FORMA","LUZ"]
        Item {
            required property string modelData
            required property int index
            y:(index===0?82:286)*u;x:27*u
            width:panel.width-2*x
            Caption {
                id:t;text:modelData;font.pixelSize:13*u;font.weight:Font.DemiBold
                font.letterSpacing:1.65*u;color:gold
            }
            Rectangle {x:t.width+14*u;width:parent.width-x;height:1;y:8*u;color:Qt.alpha(gold,.25)}
        }
    }
    Row {
        x:27*u;y:112*u;spacing:10*u
        Repeater {
            model:["Solar","Eclipse","Hélice"]
            Rectangle {
                required property int index
                required property string modelData
                objectName:"shape"+index
                readonly property bool picked:deck.shape===index
                width:(panel.width-74*u)/3;height:150*u;radius:17*u
                color:picked?Qt.tint("#0e0a0e",Qt.alpha(panel.gold,.07)):"#0e090e"
                border.color:panel.option===index?"white":picked?panel.gold:area.containsMouse?Qt.alpha(gold,.51):"#3b292d"
                border.width:picked||panel.option===index?2:1
                Image {
                    anchors.horizontalCenter:parent.horizontalCenter
                    y:7*u;width:107*u;height:width;mipmap:true
                    source:"qrc:/assets/orbita/dvg_orb_"+index+"_"+deck.tint+".png"
                }
                Caption {
                    anchors.horizontalCenter:parent.horizontalCenter;y:119*u
                    text:modelData; font.pixelSize:16*u;color:picked?panel.gold:"#eee1da"
                }
                Accessible.name:modelData;Accessible.role:Accessible.Button;Accessible.onPressAction:panel.select(index)
                MouseArea {id:area;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:panel.select(index)}
            }
        }
    }
    Row {
        x:15*u;y:319*u
        Repeater {
            model:["Carmín","Solar","Ion","Aurora","Quásar"]
            Item {
                required property int index
                required property string modelData
                readonly property bool picked:deck.tint===index
                objectName:"tint"+index
                width:(panel.width-30*u)/5;height:81*u
                Rectangle {
                    anchors.horizontalCenter:parent.horizontalCenter
                    width:49*u;height:width;radius:width/2;color:"transparent"
                    border.color:panel.option===index+3?"white":picked?panel.gold:area.containsMouse?Qt.alpha(panel.gold,.5):"transparent"
                    border.width:1.8*u
                    Rectangle {
                        anchors.centerIn:parent;width:40*u;height:width;radius:width/2
                        gradient:Gradient {
                            GradientStop {position:0;color:panel.lights[index]}
                            GradientStop {position:1;color:panel.tones[index]}
                        }
                        Glyph {visible:parent.parent.parent.picked;anchors.centerIn:parent;width:23*u;height:width;weight:2.8;name:"check";ink:"#140d10"}
                    }
                }
                Caption {anchors.horizontalCenter:parent.horizontalCenter;y:57*u;text:modelData;font.pixelSize:14*u;color:picked?panel.gold:"#e2d1cf"}
                Accessible.name:modelData;Accessible.role:Accessible.Button;Accessible.onPressAction:panel.select(index+3)
                MouseArea {id:area;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:panel.select(index+3)}
            }
        }
    }
    Column {
        x:18*u;y:410*u
        Repeater {
            model:["Animación","Iconos DVG"]
            Rectangle {
                required property int index
                required property string modelData
                objectName:"switch"+index
                readonly property bool checked:index===0 ? deck.moving:deck.themed
                width:panel.width-36*u;height:60*u
                radius:12*u;color:area.containsMouse||panel.option===index+8?Qt.alpha(panel.gold,.064):"transparent"
                border.color:panel.option===index+8?panel.gold:"transparent"
                Caption {text:modelData; x:10*u;y:6*u;font.pixelSize:17*u}
                Caption {
                    x:10*u;y:30*u;width:parent.width-84*u
                    text:index===1 ? deck.customCount+" de "+deck.count+" apps con dibujo propio":
                      !deck.gpu?"Este modo usa la esfera estática":panel.low?"En reposo para ahorrar batería":deck.appearance.rest===false?"Reposo automático desactivado":"Entra en reposo al 18 % de batería"
                    font.pixelSize:13.5*u;color:"#cbbdbb";font.weight:Font.Normal
                }
                Rectangle {
                    x: parent.width-width-10*u;anchors.verticalCenter:parent.verticalCenter
                    width:48*u;height:28*u;radius:height/2
                    color:checked?panel.gold:"#503e44"
                    Rectangle {
                        x:checked?parent.width-width-4*u:4*u
                        anchors.verticalCenter:parent.verticalCenter
                        width:20*u;height:width;radius:width/2
                        color:checked?"#180e0e":"#f1e5df"
                        Behavior on x {NumberAnimation {duration:110}}
                    }
                }
                Accessible.name:modelData;Accessible.role:Accessible.CheckBox;Accessible.checked:checked;Accessible.onPressAction:panel.select(index+8)
                MouseArea {id:area;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:panel.select(index+8)}
            }
        }
    }
    Caption {
        width:parent.width-52*u; x:26*u;y:544*u
        text:"Clic derecho en una app para fijarla o vincularla a la esfera."
        font.pixelSize:14*u;color:Qt.alpha(panel.gold,.94);font.weight:Font.Normal
        horizontalAlignment:Text.AlignHCenter
    }
    Pill {
        objectName:"done"
        x:27*u;y:581*u
        width:parent.width-2*x;height:48*u
        u:panel.u;gold:panel.gold;selected:true;text:"Listo"
        border.width:panel.option===10?3:0;border.color:"white"
        onTriggered:owner.dismiss()
    }
}
