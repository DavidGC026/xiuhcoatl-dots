// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Shapes

// The scene graph moves the plates individually. Only the four source textures
// are rasterized, independently of frame rate and the size of the output.
Item {
    id: serpent
    implicitWidth: 640
    implicitHeight: width
    property bool moving: true
    property color accent: Hub.gold
    property string glyph: ""
    property string numeral: ""
    property bool seal: false
    property real seconds: 0
    readonly property real winding: 3.35
    // Every wave completes a whole number of oscillations per revolution.
    readonly property real period: 18
    readonly property real phase: seconds * (2*Math.PI/period)
    readonly property real turn: Math.max(0,seconds-winding) * (2*Math.PI/period)
    readonly property real progress: 1 - Math.pow(1-Math.min(1,seconds/winding),1.62)
    readonly property real head: -1.92 - (1-progress)*5.62 + turn - .52*Math.sin(turn)
    readonly property real span: 5.57 + .074*Math.sin(5*phase)
    readonly property real revealed: .10 + .90*progress
    function replay() { seconds=0 }
    function settle() { seconds=winding }
    Component.onCompleted: if (!moving) settle()
    Timer {
        property double previous: 0
        running: serpent.visible && serpent.moving
        repeat: true
        interval: Hub.onBattery ? 32 : 16
        onRunningChanged: previous=0
        onTriggered: {
            const now=Date.now()
            if (previous) {
                const next=serpent.seconds+Math.max(0,Math.min(90,now-previous))*.001
                serpent.seconds=next>=serpent.winding+serpent.period ? next-serpent.period : next
            }
            previous=now
        }
    }
    // An offset wave travels down the spine. Its derivative gives the tangent
    // so the snout, scales and tail turn smoothly around the same track.
    component Joint: Item {
        required property real distance
        readonly property real angle: serpent.head-serpent.span*distance
        readonly property real wave: 3*angle + 6*serpent.phase
        readonly property real ripple: 5*angle - 3*serpent.phase
        readonly property real r: 230 + 13*Math.sin(wave) + 5*Math.sin(ripple)
        readonly property real dr: 39*Math.cos(wave) + 25*Math.cos(ripple)
        x: 320 + r*Math.cos(angle)
        y: 320 + r*Math.sin(angle)
        rotation: 90 + (angle-Math.atan2(dr,r))*180/Math.PI
    }

    Item {
        anchors.centerIn: parent
        width: 640; height: 640
        scale: serpent.width/640
        Image {
            anchors.centerIn: parent
            source: "XiuhGlow.svg"
            width: 780; height: width
            opacity: .38+.08*Math.sin(serpent.phase*5)
        }
        Image {
            anchors.centerIn: parent
            width: 441; height: width
            source: "dvg_orb_1_0.png"
            mipmap: true
        }
        // A moving highlight follows the black hole's incandescent rim.
        Repeater {
            model: 18
            delegate: Image {
                required property int index
                readonly property real a: serpent.phase*4-index*.032
                width: index===0 ? 36 : 16-index*.8
                height: width
                x: 320 + 109*Math.cos(a) - width/2
                y: 320 + 109*Math.sin(a) - width/2
                source: "XiuhGlow.svg"
                opacity: 1-index/18
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: 206; height: width; radius: width/2
            opacity: serpent.glyph || serpent.numeral || serpent.seal ? 1 : 0
            color: "#fa12080e"
            border.color: Qt.alpha(serpent.accent,.55)
            Behavior on opacity { enabled: serpent.moving; NumberAnimation {duration: 180} }
            Glyph {
                anchors.centerIn: parent
                visible: !!serpent.glyph
                width: 83; ink: serpent.accent; weight: 1.25
                name: serpent.glyph
            }
            Caption {
                anchors.centerIn: parent
                text: serpent.numeral; font.family: Hub.tech
                font.pixelSize: 76; color: serpent.accent
            }
            Mark { anchors.centerIn: parent; visible: serpent.seal; width: 102; ink: serpent.accent }
        }
        // Embers shed by the tip drift outwards, independent of the scales.
        Repeater {
            model: 52
            delegate: Item {
                required property int index
                readonly property real age: (index*.618034+serpent.seconds*(8+index%5)/serpent.period)%1
                readonly property real a: serpent.head-serpent.span*serpent.revealed-age*(.2+(index%8)*.13)
                readonly property real r: 228 + age*(index%3===0?-45:99) + 12*Math.sin(index)
                x: 320+r*Math.cos(a)
                y: 320+r*Math.sin(a)
                rotation: a*180/Math.PI
                opacity: (1-age)*Math.min(1,serpent.seconds*3)
                Image { anchors.centerIn: parent; width: 13+index%5*4; height: width; source: "XiuhGlow.svg" }
                Rectangle {
                    anchors.centerIn: parent; width: 1.1+index%3*.52; height: width*(1+index%4)
                    radius: width/2; color: index%3===0?"#ff6b28":"#fff3b3"
                }
            }
        }

        // Shorter joints at the tail hold the taper together even on tight bends.
        Repeater {
            id: scales
            model: 64
            delegate: Joint {
                required property int index
                readonly property real s: (index+1)/scales.count
                distance: s*(1.33-.33*s)
                readonly property real taper: Math.min(1,.28+3.65*(1-distance),Math.max(.46,.53+4*(serpent.revealed-distance)))
                scale: taper*(.93+.045*Math.sin(serpent.phase*9-9*distance))
                z: scales.count-index
                opacity: Math.max(0,Math.min(1,(serpent.revealed-distance)*22+.9))
                visible: opacity>0
                Image {
                    anchors.centerIn: parent
                    width: 68; height: 58; mipmap: true
                    source: "XiuhScale.svg"; sourceSize: Qt.size(176,150)
                }
                Rectangle {
                    visible: index%5===1 && index<55
                    x: -24; y: -7; width: 14; height: 14; rotation: 45
                    color: "#08433f"; border.color: "#ffdc7b"; border.width: 2
                    Rectangle {
                        anchors.centerIn: parent; width: 7; height: 7
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#c0ffdf" }
                            GradientStop { position: 1; color: "#08a99c" }
                        }
                    }
                }
            }
        }
        Joint {
            distance: 0; z: 80
            Image {
                anchors.centerIn: parent
                width: 255; height: width; opacity: .84
                source: "XiuhGlow.svg"
            }
            Item {
                scale: .69; x: -125*scale; y: -106*scale
                Image {
                    source: "XiuhHead.svg"
                    sourceSize: Qt.size(560,380)
                    width: 280; height: 190; mipmap: true
                }
                Image {
                    x: 173-width/2; y: 83-width/2
                    source:"XiuhGlow.svg"; width: 55; height: width
                    opacity: .32+.23*Math.sin(serpent.phase*10)
                }
                Shape {
                    x: 246; y: 130
                    preferredRendererType: Shape.CurveRenderer
                    transformOrigin: Item.Left
                    rotation: -5+6*Math.sin(serpent.phase*18)
                    transform: Scale { xScale: .43+.57*Math.pow(.5+.5*Math.cos(serpent.phase*11),2) }
                    ShapePath {
                        fillColor: "#ff392c"; strokeWidth: 1.1; strokeColor: "#ffad42"
                        PathSvg { path:"M0 0 Q14 -4 26 4 T50 9 L78 3 L56 13 L74 25 L49 16 Q37 15 24 10 Z" }
                    }
                }
            }
        }
    }
}
