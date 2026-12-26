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
    readonly property bool low: deck.meters.battery>=0 && deck.meters.battery<=18 && !deck.meters.plugged
    readonly property bool active: running && deck.gpu && deck.moving && !low
    property real pulse: hit.containsMouse && interactive ? .45 : 0
    readonly property string title: deck.target.name || "Personalizar"
    property alias hovered: hit.containsMouse
    signal changeDesign()
    function open(){
        if(deck.target.key)deck.launch(deck.target.key)
        else changeDesign()
    }
    Behavior on pulse {NumberAnimation {duration:300;easing.type:Easing.OutCubic}}
    scale: hit.pressed ? .96:hit.containsMouse && interactive ? 1.032:1
    Behavior on scale {NumberAnimation {duration:180;easing.type:Easing.OutCubic}}
    Image {
        anchors.fill: parent
        source: "qrc:/assets/orbita/dvg_orb_"+deck.shape+"_"+deck.tint+".png"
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
                tint: deck.tint
                pulse: orb.pulse
                running: true
                onFailed: deck.staticFallback()
            }
        }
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
