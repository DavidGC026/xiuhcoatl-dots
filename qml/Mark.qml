import QtQuick
import QtQuick.Shapes

Item {
    id: mark
    property color ink: "#ffd881"
    property color fire: "#ec143a"
    implicitWidth: 32
    implicitHeight: width
    Shape {
        anchors.centerIn: parent
        height: 36; width: 36
        scale: mark.width/36
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 2.6
            strokeColor: mark.ink
            joinStyle: ShapePath.MiterJoin
            fillColor: "transparent"
            PathSvg {path: "M18 2L34 18L18 34L2 18Z"}
        }
        ShapePath {
            strokeWidth: 3.7
            strokeColor: mark.fire
            capStyle: ShapePath.FlatCap
            PathSvg {path: "M2 18L18 34"}
        }
    }
    Rectangle {width: parent.width*.116; height: width; radius: width/2; anchors.centerIn: parent; color: mark.ink}
}
