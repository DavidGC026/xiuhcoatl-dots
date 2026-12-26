import QtQuick

Item {
    id: herald
    property date time: Hub.now
    property bool seconds: Hub.options.seconds
    property color gold: Hub.gold
    property color fire: Hub.red
    readonly property int hr: time.getHours()
    readonly property int min: time.getMinutes()
    readonly property int sec: seconds ? time.getSeconds() : 0
    implicitWidth: 212
    implicitHeight: width
    Item {
        width:240; height:240; anchors.centerIn:parent
        scale:herald.width/240
        Canvas {
            id:face
            anchors.fill:parent
            onPaint:{
                const c=getContext("2d")
                c.reset()
                c.translate(120,120)
                function circle(r,tone,weight) {
                    c.beginPath()
                    c.arc(0,0,r,0,2*Math.PI)
                    c.strokeStyle=tone
                    c.lineWidth=weight
                    c.stroke()
                }
                const g=c.createRadialGradient(0,0,14,0,0,119)
                g.addColorStop(0,"#271214")
                g.addColorStop(.8,"#140c10")
                g.addColorStop(1,"#230e12")
                c.beginPath();c.arc(0,0,119,0,2*Math.PI);c.fillStyle=g;c.fill()
                circle(118,"#eebc60",1.25)
                circle(113,"#bc1235",2)
                circle(107,"#79512c",.7)
                circle(69,"#493123",.65)
                circle(64,"#422126",.6)
                for (let t=0;t<60;t++) {
                    c.save()
                    c.rotate(t*Math.PI/30)
                    c.beginPath(); c.moveTo(0,-104)
                    c.lineTo(0,-(t%5===0?96:101))
                    c.strokeStyle=t%5===0?"#ffdb83":"#926038"
                    c.lineWidth=t%5===0?1.8:1
                    c.stroke()
                    c.restore()
                }
            }
        }
        Repeater {
            model:["XII","I","II","III","IV","V","VI","VII","VIII","IX","X","XI"]
            Text {
                required property int index
                required property string modelData
                text:modelData
                color:index%3?"#ecc477":"#ffe5ab"
                font.family:"Noto Serif"
                font.pixelSize:index%3?15:17
                x:120+Math.sin(index*Math.PI/6)*84-width/2
                y:120-Math.cos(index*Math.PI/6)*84-height/2
            }
        }
        Caption {
            text:"DVG"; anchors.horizontalCenter:parent.horizontalCenter; y:73
            color:"#d7aa63"; font.family:Hub.tech; font.letterSpacing:2; font.pixelSize:11
        }
        Mark { width:14; anchors.horizontalCenter:parent.horizontalCenter; y:145 }
        component Hand: Item {
            id:hand
            required property real length
            required property real thick
            required property color shade
            width:240;height:240
            Rectangle {
                anchors.horizontalCenter:parent.horizontalCenter
                y:120-hand.length
                height:hand.length+10
                width:hand.thick
                radius:width/2
                color:hand.shade
            }
        }
        Hand { length:52; thick:6; shade:"#efb845"; rotation:herald.hr*30+herald.min*.5 }
        Hand { length:74; thick:3; shade:"#ffdfa0"; rotation:herald.min*6+herald.sec*.1 }
        Hand { length:96; thick:1.6; shade:"#fb1745"; rotation:herald.sec*6; visible:herald.seconds
            Rectangle {
                width:5; height:5; radius:3; border.color:herald.fire; color:"#210b12"
                anchors.horizontalCenter:parent.horizontalCenter; y:130
            }
        }
        Rectangle {
            width:11; height:11; rotation:45; color:"#b30c2d"
            border.color:herald.gold; anchors.centerIn:parent
        }
    }
}
