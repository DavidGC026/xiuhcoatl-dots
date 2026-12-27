// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

Item {
    id: dial
    property bool online: false
    property bool busy: false
    property bool wireless: true
    property bool powered: true
    property int strength: 0
    property int speed: 0
    readonly property color gold: Hub.gold
    readonly property color red: Hub.red
    readonly property real fraction: online ? (wireless ? strength/100 : 1) : 0
    readonly property bool metered: online && (wireless || speed > 0)
    readonly property string value: wireless ? strength+"%" : (speed >= 1000 ? (speed/1000)+" Gb/s" : speed+" Mb/s")
    implicitHeight: width
    Accessible.role: Accessible.StaticText
    Accessible.name: !metered ? "" : wireless ? "Señal del "+strength+" %" : "Enlace de "+speed+" megabits por segundo"
    onFractionChanged: face.requestPaint()
    onGoldChanged: face.requestPaint()
    onRedChanged: face.requestPaint()
    Canvas {
        id: face
        anchors.fill: parent
        antialiasing: true
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.translate(width/2,height/2)
            ctx.scale(width/160,height/160)
            const pi = Math.PI
            const start = .75*pi, end = 2.25*pi
            const alpha = (color,opacity) => Qt.alpha(color,opacity).toString()
            function stroke(r,a,b,ink,thickness) {
                ctx.beginPath(); ctx.arc(0,0,r,a,b)
                ctx.strokeStyle=ink;ctx.lineWidth=thickness;ctx.stroke()
            }
            const glow = ctx.createRadialGradient(0,0,5,0,0,80)
            glow.addColorStop(0,"#160c11")
            glow.addColorStop(.61,"#210e16")
            glow.addColorStop(.74,alpha(dial.red,.25))
            glow.addColorStop(1,alpha(dial.red,0))
            ctx.fillStyle=glow;ctx.fillRect(-80,-80,160,160)
            stroke(72,0,2*pi,alpha(dial.gold,.28),.8)
            stroke(52,0,2*pi,alpha(dial.gold,.24),.9)
            stroke(58,start,end,alpha(dial.gold,.14),4)
            for (let i=0;i<60;++i) {
                const a=pi*i/30
                ctx.beginPath()
                ctx.moveTo(68*Math.cos(a),68*Math.sin(a))
                const r=i%5===0?62:65
                ctx.lineTo(r*Math.cos(a),r*Math.sin(a))
                ctx.strokeStyle=alpha(dial.gold, i%5===0?.88:.34)
                ctx.lineWidth=i%5===0?1.65:1; ctx.stroke()
            }
            ctx.lineCap="round"
            if (dial.fraction > 0) {
                const tip=start+(end-start)*dial.fraction
                const grad=ctx.createLinearGradient(-54,18,52,-24)
                grad.addColorStop(0,dial.red.toString());grad.addColorStop(1,dial.gold.toString())
                stroke(58,start,tip,alpha(dial.red,.21),10)
                stroke(58,start,tip,grad,4.5)
                ctx.beginPath();ctx.arc(58*Math.cos(tip),58*Math.sin(tip),3.5,0,2*pi)
                ctx.fillStyle=Hub.pale.toString();ctx.fill()
            }
            for (let i=0;i<4;++i) {
                ctx.save();ctx.rotate(pi*i/2);ctx.translate(0,-72);ctx.rotate(pi/4)
                ctx.fillStyle=i%2===0?dial.gold.toString():dial.red.toString()
                ctx.fillRect(-2.6,-2.6,5.2,5.2);ctx.restore()
            }
            stroke(58,pi*.365,pi*.635,alpha(dial.red,.8),2)
        }
    }
    Column {
        anchors.centerIn: parent
        spacing: 3
        Glyph {
            anchors.horizontalCenter: parent.horizontalCenter
            name: !dial.wireless ? "ethernet" : dial.powered ? "wifi" : "offline"
            width: Math.round(dial.width*(dial.metered?.20:.27)); ink: dial.gold
        }
        Caption {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: dial.metered
            font.family: Hub.tech
            font.pixelSize: Math.round(dial.width*(dial.wireless?.137:.091))
            color: Hub.pale
            text: dial.value
        }
    }
    Item {
        anchors.fill: parent
        visible: dial.busy
        RotationAnimation on rotation {
            from:0;to:360;duration:1350;loops:Animation.Infinite
            running:dial.busy && Hub.options.orbSignals
        }
        Rectangle {
            width:12;height:12;radius:6;color:Qt.alpha(Hub.gold,.28)
            x:parent.width/2-6;y:parent.height*.05-6
            Rectangle {anchors.centerIn:parent;width:6;height:6;radius:3;color:Hub.pale}
        }
    }
}
