// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

Item {
    id: dial
    required property var radio
    readonly property bool busy: radio.scanning || radio.busy
    readonly property int level: radio.level(radio.focusDevice)
    readonly property color gold: radio.powered ? Hub.gold : Hub.muted
    readonly property color fire: !radio.powered ? Hub.muted : Hub.red
    implicitHeight: width
    Accessible.role: Accessible.StaticText
    Accessible.name: level>=0 ? "Batería del equipo al "+level+" %" : ""
    onGoldChanged: face.requestPaint()
    onFireChanged: face.requestPaint()
    onLevelChanged: face.requestPaint()
    Canvas {
        id: face
        anchors.fill:parent
        antialiasing:true
        onPaint: {
            const c=getContext("2d")
            c.reset()
            c.translate(width/2,height/2)
            c.scale(width/160,height/160)
            const pi=Math.PI, turn=pi*2
            const a=(color,opacity)=>Qt.alpha(color,opacity).toString()
            function arc(r,begin,end,color,w) {
                c.beginPath();c.arc(0,0,r,begin,end);c.lineWidth=w;c.strokeStyle=color;c.stroke()
            }
            const bloom=c.createRadialGradient(0,0,12,0,0,80)
            bloom.addColorStop(0,"#150b11");bloom.addColorStop(.52,"#280e17")
            bloom.addColorStop(.71,a(dial.fire,.27));bloom.addColorStop(1,a(dial.fire,0))
            c.fillStyle=bloom;c.fillRect(-80,-80,160,160)
            arc(73,0,turn,a(dial.gold,.4),.7)
            arc(50,0,turn,a(dial.gold,.3),.8)
            arc(45,0,turn,a(dial.fire,.28),1)
            for (let i=0;i<60;++i) {
                c.save(); c.rotate(turn*i/60)
                c.fillStyle=a(dial.gold,i%5===0?.9:.38)
                c.fillRect(-.7,-70,1.4,i%5===0?6:3)
                if (i%15===0) {
                    c.translate(0,-73);c.rotate(pi/4)
                    c.fillStyle=(i%30===0?dial.gold:dial.fire).toString()
                    c.fillRect(-2.8,-2.8,5.6,5.6)
                }
                c.restore()
            }
            const ring=c.createLinearGradient(-50,-40,49,42)
            ring.addColorStop(0,dial.fire.toString())
            ring.addColorStop(.52,"#ff935e")
            ring.addColorStop(1,dial.gold.toString())
            c.lineCap="round"
            arc(57,0,turn,a(dial.gold,.16),4)
            if (dial.level<0) {
                for (let j=0;j<3;++j) {
                    const f=j*turn/3
                    arc(57,f+.12,f+1.64,a(dial.fire,.22),7)
                    arc(57,f+.12,f+1.64,a(dial.gold,.83),2)
                }
            } else if (dial.level>0) {
                const begin=-pi/2,end=begin+turn*dial.level/100
                arc(57,begin,end,a(dial.fire,.34),10)
                arc(57,begin,end,ring,4.8)
                c.fillStyle=Hub.pale.toString()
                c.beginPath();c.arc(Math.cos(end)*57,Math.sin(end)*57,3,0,turn);c.fill()
            }
        }
    }
    Item {
        anchors.fill:parent
        visible:dial.busy
        RotationAnimation on rotation {
            running:dial.busy && dial.visible && Hub.options.orbSignals
            from:0;to:360;duration:2000;loops:Animation.Infinite
        }
        Repeater {
            model:18
            Item {
                required property int index
                anchors.fill:parent
                rotation:-index*4
                Rectangle {
                    width:parent.width*.035; height:width; radius:width/2
                    anchors.horizontalCenter:parent.horizontalCenter
                    y:parent.height*.045-width/2
                    color:Qt.alpha(dial.gold,1-parent.index/18)
                }
            }
        }
        Rectangle {
            width:14;height:14;radius:7;color:Qt.alpha(dial.gold,.32)
            anchors.horizontalCenter:parent.horizontalCenter;y:parent.height*.045-7
            Rectangle {anchors.centerIn:parent;width:7;height:7;radius:4;color:Hub.pale}
        }
    }
    Column {
        anchors.centerIn:parent; spacing:3
        Glyph {
            anchors.horizontalCenter:parent.horizontalCenter
            name:dial.radio.pairingPage && !dial.radio.focusDevice?"radar":dial.radio.glyph(dial.radio.focusDevice)
            width:Math.round(dial.width*(dial.level>=0?.212:.31));ink:dial.gold
        }
        Caption {
            visible:dial.level>=0
            anchors.horizontalCenter:parent.horizontalCenter
            font.family:Hub.tech;font.pixelSize:Math.round(dial.width*.127)
            color:dial.level<=15?"#ff9c92":Hub.pale
            text:dial.level+"%"
        }
    }
}
