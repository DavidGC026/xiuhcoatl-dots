import QtQuick
Item {
    id: meter
    required property string title
    required property string glyph
    required property int value
    required property string detail
    required property color gold
    required property color deep
    required property real u
    implicitHeight: 65*u
    Accessible.role: Accessible.ProgressBar
    Accessible.name: title+" "+detail
    Glyph {
        name: meter.glyph; ink: gold; width: 20*u; height: width; x:0; y: 2*u
    }
    Caption {
        x: 30*u; height: 24*u
        width: parent.width-114*u
        text: meter.title
        font.pixelSize: 16*u
        color: "#f6e9df"
    }
    Caption {
        font.family: "Orbitron"
        font.pixelSize: 18*u
        font.weight: Font.DemiBold
        anchors.right: parent.right
        height: 23*u
        color: meter.gold
        text: value>=0 ? value+" %" : "—"
    }
    Row {
        width: parent.width
        y: 31*u
        spacing: 1.75*u
        Repeater {
            model: 46
            Rectangle {
                required property int index
                width: (meter.width-parent.spacing*45)/46
                height: 5.5*u
                radius: 1*u
                color: index < Math.round(46*meter.value/100)
                    ? Qt.tint(meter.gold,Qt.alpha(meter.deep,Math.pow(index/45,1.6))) : "#352529"
            }
        }
    }
    Caption {
        width: parent.width
        y: 43*u
        text: meter.detail
        font.weight: Font.Normal
        font.pixelSize: 13.5*u
        color: "#cbbdbd"
    }
}
