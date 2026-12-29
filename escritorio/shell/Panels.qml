import QtQuick
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id:win
    required property string outputName
    readonly property string page:Hub.page
    readonly property bool welcoming:page==="welcome"
    readonly property var routes:({
        system:["Centro de control","Control.qml"],
        energy:["Centro de energía","Energy.qml"],
        history:["Capturas y videos","History.qml"],
        updates:["Actualizaciones","Updates.qml"],
        phone:["Teléfono","Phone.qml"],
        displays:["Pantallas","Displays.qml"],
        appearance:["Apariencia","Appearance.qml"],
        recorder:["Grabación","Recorder.qml"],
        settings:["Ajustes de escritorio","SettingsPage.qml"],
        wallpaper:["Fondos","Walls.qml"],
        clocks:["Reloj","Clocks.qml"],
        calendar:["Calendario","Agenda.qml"],
        music:["Música","Music.qml"],
        network:["Conexiones de red","NetworkPage.qml"],
        bluetooth:["Bluetooth","RadioPage.qml"],
        volume:["Sonido","Sound.qml"],
        power:["Sesión y energía","Power.qml"],
        shortcuts:["Atajos de teclado","Lists.qml"],
        clipboard:["Portapapeles","Lists.qml"],
        windows:["Ventanas abiertas","Lists.qml"],
        notifications:["Notificaciones","Inbox.qml"]
    })
    readonly property var route:routes[page] || []
    WlrLayershell.namespace:"xiuhcoatl-panel"
    WlrLayershell.layer:WlrLayer.Overlay
    WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive
    anchors {top:true;bottom:true;left:true;right:true}
    exclusionMode:ExclusionMode.Ignore
    color:"transparent"
    visible:page!=="" && Hub.sheetScreen===outputName
    Loader {
        anchors.fill:parent
        active:win.visible && win.welcoming
        focus:active
        source:"Welcome.qml"
        onLoaded: {
            item.forceActiveFocus()
            Hub.welcomeShown()
        }
        onStatusChanged:if(status===Loader.Error && win.welcoming)Hub.close()
    }
    Item {
        id:root;anchors.fill:parent;visible:!win.welcoming;focus:visible
        Keys.onEscapePressed:Hub.close()
        Keys.onBackPressed:Hub.back()
        Rectangle {anchors.fill:parent; color:"#51060307"}
        MouseArea {
            anchors.fill:parent;acceptedButtons:Qt.AllButtons
            onClicked:Hub.close()
        }
        Rectangle {
            id:card
            readonly property bool center:win.page==="calendar" || win.page==="power" || win.page==="windows"
            readonly property bool wide:["shortcuts","wallpaper","windows","displays","history","updates","appearance"].includes(win.page)
            width:Math.min(win.width-26,["network","bluetooth"].includes(win.page)?524:wide?610:456)
            height:Math.min(win.height-85,118+(section.item?.implicitHeight || 0))
            x: center ? Math.round((root.width-width)*.5) : win.width-width-16
            y:win.page==="power"||win.page==="windows"?Math.round((win.height-height)*.5):60
            color:Hub.paper
            gradient:Gradient {
                GradientStop {position:0;color:Qt.alpha(Qt.tint("#160f14",Qt.alpha(Hub.red,.087)),Hub.alpha)}
                GradientStop {position:.29;color:Qt.alpha("#150c10",Hub.alpha)}
                GradientStop {position:1;color:Qt.alpha("#110a0e",Hub.alpha)}
            }
            radius:25;border.width:1;border.color:Qt.alpha(Hub.gold,.53)
            MouseArea {anchors.fill:parent;acceptedButtons:Qt.AllButtons}
            Item {
                x:22;y:16;width:parent.width-44;height:62
                Row {
                    id:header
                    height:parent.height; spacing:12
                    Chip {
                        glyph:"back";visible:Hub.previousPage!=="";onClicked:Hub.back()
                        anchors.verticalCenter:parent.verticalCenter;tip:"Volver"
                    }
                    Column {
                        spacing:6
                        anchors.verticalCenter:parent.verticalCenter
                        Row {
                            spacing:7
                            Mark {width:16}
                            Caption {text:"XIUHCÓATL"; font.family:Hub.tech;color:Hub.gold;font.letterSpacing:2;font.pixelSize:11}
                        }
                        Caption {
                            text:win.route[0] || ""
                            width:card.width-(Hub.previousPage?155:104)
                            font.pixelSize:card.width<380?21:25; font.weight:Font.DemiBold
                        }
                    }
                }
                Chip {
                    anchors.right:parent.right; anchors.verticalCenter:parent.verticalCenter
                    glyph:"close"; tip:"Cerrar"; onClicked:Hub.close()
                }
            }
            Rectangle {x:22; y:85; width:parent.width-44; color:"#473029"; height:1}
            Flickable {
                id:view
                x:12;y:99;width:parent.width-24; height:parent.height-118
                contentHeight:section.item?.implicitHeight || 0
                contentWidth:width
                boundsBehavior:Flickable.StopAtBounds
                interactive:contentHeight>height+1
                clip:true
                QQC.ScrollBar.vertical: QQC.ScrollBar {policy:view.contentHeight>view.height+1?QQC.ScrollBar.AsNeeded:QQC.ScrollBar.AlwaysOff}
                Loader {
                    id:section
                    readonly property real pageHeight:win.height-203
                    x:10; width:parent.width-20
                    active:win.visible && !win.welcoming
                    focus:true
                    source:win.route[1] || ""
                    onSourceChanged:view.contentY=0
                }
            }
        }
    }
}
