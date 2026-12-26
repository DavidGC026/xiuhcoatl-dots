import QtQuick
Item {
    id: initial
    width: 1280; height: 720
    readonly property bool compact: width < 930 || width < height*1.16 || height < 586
    readonly property real frameWidth: Math.min(width,height*2.13)
    readonly property real u: Math.max(.72,Math.min(1.8,frameWidth/(compact?860:1510),height/(compact?780:930)))
    readonly property real railWidth: compact ? 0:Math.min(frameWidth*.328,height*.568)
    readonly property real gap: compact ? Math.min(width*.04,31*u):Math.min(frameWidth*.041,67*u)
    Rectangle {
        color:"#181116";border.color:"#675137";border.width:1.25
        x:(initial.width-frameWidth)/2+railWidth+gap
        y:(compact?63*u:parent.height*.066)-height/2
        width:frameWidth-railWidth-gap*2-133*u
        height:53*u;radius:height/2
        Rectangle {x:57*u;anchors.verticalCenter:parent.verticalCenter;width:1.8*u;height:22*u;color:"#ffd881"}
    }
}
