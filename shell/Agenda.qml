import QtQuick

Column {
    id:agenda
    spacing:13
    property int monthShift:0
    readonly property date first:new Date(Hub.now.getFullYear(),Hub.now.getMonth()+monthShift,1,12)
    readonly property int start:(first.getDay()+6)%7
    readonly property int cell:Math.floor(width/7)
    Row {
        width:parent.width; spacing:5;height:39
        Chip {glyph:"back"; tip:"Mes anterior";onClicked:agenda.monthShift--}
        Caption {
            width:parent.width-86; height:38; horizontalAlignment:Text.AlignHCenter
            text:Hub.cap(Hub.locale.toString(agenda.first,"MMMM yyyy"));font.pixelSize:20;color:Hub.gold
        }
        Chip {glyph:"forward";tip:"Mes siguiente";onClicked:agenda.monthShift++}
    }
    Grid {
        columns:7;rowSpacing:3
        anchors.horizontalCenter:parent.horizontalCenter
        Repeater {
            model:["LU","MA","MI","JU","VI","SÁ","DO"]
            Caption {
                required property string modelData
                text:modelData;width:agenda.cell;height:28;horizontalAlignment:Text.AlignHCenter
                font.pixelSize:13;color:Hub.muted;font.letterSpacing:1.4
            }
        }
        Repeater {
            model:42
            Item {
                id:day
                required property int index
                readonly property date dateInCell:new Date(agenda.first.getFullYear(),agenda.first.getMonth(),1+index-agenda.start,12)
                readonly property bool today:dateInCell.toDateString()===Hub.now.toDateString()
                readonly property bool inside:dateInCell.getMonth()===agenda.first.getMonth()
                width:agenda.cell;height:Math.min(width,45)
                Rectangle {visible:day.today;width:Math.min(day.width,41);height:width;radius:width/2;anchors.centerIn:parent;color:Hub.gold}
                Caption {
                    anchors.centerIn:parent
                    text:day.dateInCell.getDate();font.pixelSize:17
                    color:day.today?Hub.ink:!day.inside?"#795f5e":index%7>4?Hub.gold:Hub.pale
                }
            }
        }
    }
    Row {
        anchors.horizontalCenter:parent.horizontalCenter;spacing:12
        Chip {text:"Hoy";glyph:"calendar";onClicked:agenda.monthShift=0}
        Chip {text:"Reloj";glyph:"clock";onClicked:Hub.sub("clocks")}
    }
    LineItem {
        visible:Hub.weatherText.length>0
        glyph:Hub.weatherIcon;title:Hub.weatherText+"   ·   "+Hub.weatherSummary
        detail:"Open-Meteo  ·  "+Hub.weatherTime
        onClicked:Qt.openUrlExternally("https://open-meteo.com/")
    }
}
