import QtQuick

Item {
    id: shell
    required property var info
    property bool themed: deck.themed
    property bool badge: true
    property bool hasArt: themed && !!info.art
    Image {
        anchors.fill: parent
        visible: shell.themed
        source: !visible ? "" : shell.hasArt ? shell.info.art : "qrc:/assets/icons/frame.png"
        asynchronous: true
        fillMode: Image.PreserveAspectFit
        mipmap: true
        smooth: true
    }
    Image {
        visible: !shell.hasArt
        width: shell.width*(shell.themed?.53:.84)
        height: width
        anchors.centerIn: parent
        source: visible && shell.info.system ? shell.info.system : ""
        sourceSize.width: 160
        sourceSize.height: 160
        fillMode: Image.PreserveAspectFit
        mipmap: true
    }
    Rectangle {
        visible: shell.badge && !!shell.info.android
        width: parent.width*.285
        height: width
        radius: height/2
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        border.color: "#280f12"; border.width: 1.5
        color: "#ffe3a3"
        Glyph {anchors.centerIn: parent; width: parent.width*.81; height: width; name: "android"; ink: "#230d12"; solid: true}
        Repeater {
            model: 2
            Rectangle {
                required property int index
                width: parent.width*.084; height: width; radius: width/2
                x: parent.width*(index===0?.33:.58)
                y: parent.width*.42
                color: "#ffe3a3"
            }
        }
    }
}
