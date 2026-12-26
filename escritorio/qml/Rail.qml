import QtQuick

Item {
    id: rail
    required property color gold
    required property color deep
    required property real u
    required property var now
    required property bool running
    signal settings()
    readonly property real orbSize: Math.min(width-20*u,height*.429)
    readonly property real centerY: height*.454
    readonly property real statsWidth: Math.min(width-66*u,321*u)
    readonly property var locale: Qt.locale("es_MX")
    readonly property string dateLine: locale.toString(now,"dddd, d 'de' MMMM")
    Row {
        id: logo
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height*.066-height/2
        spacing: 11*u
        Mark {ink: gold;fire: deep; width: 29*u;height:width; anchors.verticalCenter: parent.verticalCenter}
        Caption {text:"DVG";font.family:"Orbitron";font.letterSpacing:3.7*u;font.pixelSize:19*u;font.weight:Font.DemiBold; anchors.verticalCenter:parent.verticalCenter}
        Rectangle {width:1;height:18*u;color:Qt.alpha(gold,.33);anchors.verticalCenter:parent.verticalCenter}
        Caption {text:"XIUHCÓATL"; color: gold; font.family:"Orbitron"; font.pixelSize:13*u;font.letterSpacing:1.9*u; anchors.verticalCenter:parent.verticalCenter}
    }
    Row {
        id: clock
        y: parent.height*.148-height/2
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 4*u
        Caption {
            text: Qt.formatTime(now,"HH")
            font.family: "Orbitron";font.weight: Font.Medium
            font.pixelSize: 64*u
        }
        Caption {
            text: "∶"
            color: gold
            anchors.verticalCenter: parent.verticalCenter
            font.family: "Noto Sans"; font.weight: Font.Normal;font.pixelSize:53*u
        }
        Caption {
            text: Qt.formatTime(now,"mm")
            font.family:"Orbitron";font.weight:Font.Medium;font.pixelSize:64*u
        }
    }
    Caption {
        text: rail.dateLine.charAt(0).toUpperCase()+rail.dateLine.slice(1)
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        color: rail.gold
        font.pixelSize: 18*u
        font.weight: Font.Normal
        y: parent.height*.211-height/2
    }
    Orb {
        id: orb
        objectName: "sphere"
        anchors.horizontalCenter: parent.horizontalCenter
        y: rail.centerY-height/2
        width: rail.orbSize; height: width
        gold: rail.gold;deep: rail.deep;u:rail.u;running:rail.running
        onChangeDesign: rail.settings()
    }
    Pill {
        id: open
        objectName: "target"
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height*.690-height/2
        u: rail.u
        gold: rail.gold
        glyph: deck.target.key ? "voice":"sliders"
        text: orb.title.length>21 ? orb.title.slice(0,20)+"…":orb.title
        hint: deck.target.key?"Abrir "+orb.title:"Personalizar"
        height: 39*u
        flat: true
        onTriggered: orb.open()
        Glyph {
            anchors.left: parent.right;anchors.leftMargin:-11*u
            anchors.verticalCenter: parent.verticalCenter
            name:"arrow";ink:gold;width:14*u;height:width
            visible: !!deck.target.key
        }
    }
    Meter {
        title:"Memoria RAM";glyph:"chip"
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height*.753
        width: rail.statsWidth
        value: deck.meters.ram
        detail: deck.meters.ramText
        u: rail.u;gold:rail.gold;deep:rail.deep
    }
    Meter {
        title:"Almacenamiento";glyph:"disk"
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height*.843
        width: rail.statsWidth
        value: deck.meters.disk
        detail: deck.meters.diskText
        u:rail.u;gold:rail.gold;deep:rail.deep
    }
    Item {
        x: (parent.width-width)/2
        width: rail.statsWidth
        height: 24*rail.u
        y: parent.height*.938
        visible: deck.meters.battery>=0
        Glyph {
            id: bat
            ink: gold;name:"battery";width:22*u;height:width
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                x: parent.width*.16;y: parent.height*.318
                height: parent.height*.36;width: Math.max(0,parent.width*.57*deck.meters.battery/100)
                radius: .9*u;color: gold
            }
        }
        Caption {
            x: 30*u; height: parent.height
            text: deck.meters.charging?"Cargando":deck.meters.plugged?"Conectado":"Batería"
            font.pixelSize: 15*u;color: "#ddcfca"
        }
        Caption {
            anchors.right: parent.right
            height: parent.height
            text: deck.meters.battery+" %"
            font.family:"Orbitron";font.pixelSize: 15*u;font.weight:Font.Medium
            color: gold
        }
    }
}
