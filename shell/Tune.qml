import QtQuick
import QtQuick.Controls as QQC

Item {
    id:tune
    required property int value
    required property string title
    required property string glyph
    property bool muted:false
    signal moved(int level)
    signal clicked()
    implicitHeight:57
    implicitWidth:parent?.width||300
    Chip {
        glyph:tune.glyph
        plain:true;height:36; active:true
        anchors.verticalCenter:parent.verticalCenter
        onClicked:tune.clicked()
    }
    Caption {
        x:48; y:5
        width:parent.width-108
        text:tune.title
        font.pixelSize:15
    }
    Caption {
        anchors.right:parent.right;anchors.rightMargin:3
        y:5
        text:tune.value<0?"—":Math.round(slider.value)+"%"
        color:Hub.gold;font.pixelSize:14
    }
    QQC.Slider {
        id:slider
        x:47;y:23;width:parent.width-49;height:32
        from:tune.glyph==="sun"?1:0;to:100;stepSize:1
        enabled:tune.enabled&&tune.value>=0
        value:Math.max(0,tune.value)
        onMoved:post.restart()
        onPressedChanged: if(!pressed && post.running) {post.stop();tune.moved(Math.round(value))}
        Timer {id:post;interval:65;onTriggered:tune.moved(Math.round(slider.value))}
        horizontalPadding:1
        background:Rectangle {
            x:slider.leftPadding; y:(slider.height-height)/2
            width:slider.availableWidth; height:7; radius:4
            color:"#503235"
            Rectangle {
                width:slider.visualPosition*parent.width
                height:parent.height; radius:4
                opacity:tune.muted?.38:1
                gradient:Gradient {
                    orientation:Gradient.Horizontal
                    GradientStop {position:0;color:"#c11136"}
                    GradientStop {position:.75;color:"#ff9951"}
                    GradientStop {position:1;color:Hub.gold}
                }
            }
        }
        handle:Rectangle {
            x:slider.leftPadding+slider.visualPosition*(slider.availableWidth-width)
            y:(slider.height-height)/2
            width:slider.pressed?20:17;height:width;radius:width/2
            color:Hub.gold;border.color:"#39171b";border.width:2
        }
    }
}
