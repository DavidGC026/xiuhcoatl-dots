import QtQuick
import Dvg.Orbita

Item {
    id: orb
    required property color gold
    required property color deep
    required property real u
    property bool interactive: true
    property int fps:24
    property bool running: true
    readonly property bool low: deck.appearance.rest!==false && deck.meters.battery>=0 && deck.meters.battery<=18 && !deck.meters.plugged
    readonly property string activity: deck.appearance.activity || ""
    readonly property string activityText:({listening:"Escuchando",thinking:"Procesando",recording:"Grabando",paused:"En pausa",transfer:"Transferencia lista"})[activity] || ""
    readonly property int light:({listening:5,thinking:2,recording:6,paused:1,transfer:7})[activity] ?? deck.tint
    readonly property int staticTint:({listening:1,thinking:2,recording:0,paused:1,transfer:3})[activity] ?? deck.tint
    readonly property color signalColor:({listening:"#ffdc65",thinking:"#55c0ff",recording:"#ff193d",paused:"#ffb65b",transfer:"#35f596"})[activity] || gold
    readonly property bool active: running && deck.gpu && deck.moving && !low
    property real beat:0
    readonly property real pulse: Math.max(hoverPulse,activity==="recording"?.21+beat*.64:activityText ? .36 : 0)
    property real hoverPulse: hit.containsMouse && interactive ? .45 : 0
    readonly property string title: deck.target.name || "Personalizar"
    property alias hovered: hit.containsMouse
    signal changeDesign()
    function open(){
        if(deck.target.key)deck.launch(deck.target.key)
        else changeDesign()
    }
    Behavior on hoverPulse {NumberAnimation {duration:300;easing.type:Easing.OutCubic}}
    scale: hit.pressed ? .96:hit.containsMouse && interactive ? 1.032:1
    Behavior on scale {NumberAnimation {duration:180;easing.type:Easing.OutCubic}}
    Image {
        anchors.fill: parent
        source: "qrc:/assets/orbita/dvg_orb_"+deck.shape+"_"+orb.staticTint+".png"
        visible: !orb.active
        smooth: true
        mipmap: true
    }
    Loader {
        anchors.fill: parent
        active: orb.active
        sourceComponent: Component {
            Plasma {
                fps:orb.fps
                shape: deck.shape
                tint: orb.light
                pulse: orb.pulse
                running: true
                onFailed: deck.staticFallback()
            }
        }
    }
    SequentialAnimation on beat {
        running:orb.running && deck.moving && !orb.low && (orb.activity==="recording" || orb.activity==="listening")
        loops:Animation.Infinite
        NumberAnimation {to:1;duration:660;easing.type:Easing.InOutSine}
        NumberAnimation {to:0;duration:730;easing.type:Easing.InOutSine}
        onStopped:orb.beat=0
    }
    // Keep an inexpensive, legible signal even with software rendering.
    Rectangle {
        id:signalRing
        anchors.centerIn:parent
        width:parent.width*.895;height:width;radius:width/2;color:"transparent"
        border.color:orb.signalColor;border.width:Math.max(1,2.3*orb.u)
        visible:!!orb.activityText || orb.low && deck.moving
        opacity:orb.activityText ? .65+.3*orb.beat:.27+rest
        scale:1+.018*orb.beat
        Rectangle {
            anchors.horizontalCenter:parent.horizontalCenter;y:-width/2
            color:orb.signalColor;width:Math.max(4,9*orb.u);height:width;rotation:45
        }
        // One small pulse at long intervals, instead of the GPU animation.
        Timer {
            running:orb.low && orb.running && deck.moving && !orb.activityText
            interval:6400;repeat:true
            onTriggered:restLight.restart()
        }
        SequentialAnimation {
            id:restLight
            NumberAnimation {target:signalRing;property:"rest";to:.22;duration:620}
            NumberAnimation {target:signalRing;property:"rest";to:0;duration:820}
        }
        property real rest:0
    }
    Accessible.role: Accessible.Button
    Accessible.name: "Esfera · "+title
    Accessible.onPressAction: open()
    MouseArea {
        id: hit
        anchors.fill: parent
        anchors.margins: 10*orb.u
        enabled: orb.interactive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton|Qt.RightButton
        onClicked: e=>e.button===Qt.RightButton?orb.changeDesign():orb.open()
    }
}
