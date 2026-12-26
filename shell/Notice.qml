import QtQuick

Rectangle {
    id:noticeCard
    required property var notice
    property bool floating:false
    readonly property var buttons:(notice?.actions||[]).filter(a=>a.identifier!=="default")
    implicitWidth:parent?.width||402
    implicitHeight:copy.implicitHeight+31
    color:floating?"#fc1b0f14":"#1d1015"
    border.color:hover.containsMouse||floating?"#b68045":Hub.line
    radius:20
    MouseArea {
        id:hover; anchors.fill:parent;hoverEnabled:true
        cursorShape:Qt.PointingHandCursor
        onClicked:Hub.useNotice(noticeCard.notice)
    }
    Column {
        id:copy
        x:16; y:15; width:parent.width-32;spacing:6
        Row {
            width:parent.width;spacing:7
            Mark {width:18;anchors.verticalCenter:parent.verticalCenter}
            Caption {
                text:noticeCard.notice?.appName || "Xiuhcóatl";font.pixelSize:14;color:Hub.gold
                width:parent.width-65
            }
        }
        Caption {
            text:noticeCard.notice?.summary || "";width:parent.width-22
            font.pixelSize:17;wrapMode:Text.Wrap;maximumLineCount:2
        }
        Caption {
            visible:text.length>0;text:noticeCard.notice?.body || ""
            width:parent.width;color:Hub.muted;font.pixelSize:15;font.weight:Font.Normal
            wrapMode:Text.Wrap;maximumLineCount:noticeCard.floating?3:8
        }
        Flow {
            visible:noticeCard.buttons.length>0; width:parent.width;spacing:5
            Repeater {
                model:noticeCard.buttons.slice(0,3)
                Chip {
                    required property var modelData
                    height:32;text:modelData.text.length>29?modelData.text.slice(0,28)+"…":modelData.text
                    size:14;onClicked:{Hub.popup=null;Hub.close();modelData.invoke()}
                }
            }
        }
    }
    Chip {
        x:parent.width-43;y:8;height:32;glyph:"close";plain:true;icon:16;tip:"Descartar"
        onClicked:Hub.forget(noticeCard.notice)
    }
}
