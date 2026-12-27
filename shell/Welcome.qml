// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

FocusScope {
    id: tour
    readonly property var steps: ["Órbita","Apariencia","Espacios","Conexiones","Capturas","Listo"]
    property int step: 0
    property var choices: [0,Hub.theme,1,0,0,0]
    readonly property int choice: choices[step]
    readonly property color gold: step===1 ? Hub.palette[choices[1]] : Hub.gold
    readonly property bool stacked: width<780 || width<height*1.14
    readonly property real unit: Math.max(.82,Math.min(1.29,stacked ? width/590 : width/1310,height/(stacked?1030:788)))
    readonly property real edge: Math.max(14,width*.065,(width-1640)/2)
    readonly property bool low: Hub.options.orbRest && Hub.onBattery && Hub.charge<=18
    property bool paused: low
    property bool leaving: false
    property real fade: 1
    opacity: fade
    FileView {
        path: (Quickshell.env("XDG_CONFIG_HOME") || Hub.home+"/.config")+"/dvg-orbita/preferencias.json"
        printErrors: false
        onLoaded: {
            try {
                if (JSON.parse(text()).motion===false) {
                    tour.paused=true
                    serpent.settle()
                }
            } catch (e) {}
        }
    }
    function choose(n) {
        const next=choices.slice()
        next[step]=n
        choices=next
    }
    function jump(n) {
        if (leaving || n===step || n<0 || n>=steps.length) return
        step=n
        if (step===1) choose(Hub.theme)
        stage.contentY=0
        tour.forceActiveFocus()
        if (!paused) reveal.restart()
    }
    function advance() {
        if (leaving) return
        if (lesson.last) {
            leaving=true
            if (paused) finish()
            else out.start()
            return
        }
        if (lesson.preview) Hub.options.theme=choice
        jump(step+1)
    }
    function finish() {
        const screenName=Hub.sheetScreen
        const screen=Quickshell.screens.find(s=>s.name===screenName)
        const occupied=screen && Hyprland.monitorFor(screen)?.activeWorkspace?.toplevels?.values?.length>0
        if (occupied) Hub.act(["inicio",screenName])
        else Hub.close()
    }
    function restart() {
        serpent.replay()
        paused=false
    }
    Keys.onPressed: event => {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        event.accepted=true
        if (event.key===Qt.Key_Escape) Hub.close()
        else if (event.key===Qt.Key_Left || event.key===Qt.Key_Backspace) jump(step-1)
        else if (event.key===Qt.Key_Right) jump(step+1)
        else if (event.key===Qt.Key_Home) jump(0)
        else if (event.key===Qt.Key_End) jump(steps.length-1)
        else if (event.key>=Qt.Key_1 && event.key<=Qt.Key_6) jump(event.key-Qt.Key_1)
        else if (event.key===Qt.Key_Space) { if (!event.isAutoRepeat) paused=!paused }
        else if (event.key===Qt.Key_Return || event.key===Qt.Key_Enter) { if (!event.isAutoRepeat) advance() }
        else event.accepted=false
    }
    ParallelAnimation {
        id: reveal
        NumberAnimation {target:lesson; property:"opacity"; from:.26; to:1; duration:230; easing.type:Easing.OutQuad}
        NumberAnimation {target:lesson; property:"lift"; from:12; to:0; duration:265; easing.type:Easing.OutCubic}
    }
    ParallelAnimation {
        id: out
        NumberAnimation {target:tour;property:"fade";to:0;duration:540;easing.type:Easing.InCubic}
        NumberAnimation {target:serpent;property:"scale";to:1.22;duration:540;easing.type:Easing.InOutCubic}
        onFinished: tour.finish()
    }

    // Keep the desktop itself private behind a full-screen, themed backdrop.
    Rectangle { anchors.fill:parent; color:"#0f070c" }
    Image {
        anchors.fill:parent
        source:"file://"+Hub.defaultWall
        sourceSize.width:Math.min(1920,Math.round(tour.width))
        fillMode:Image.PreserveAspectCrop
        asynchronous:true
        opacity:.29
    }
    Rectangle {
        anchors.fill:parent
        gradient:Gradient {
            orientation:Gradient.Horizontal
            GradientStop {position:0;color:"#26150709"}
            GradientStop {position:.26;color:"#74130309"}
            GradientStop {position:.63;color:"#dc0e080d"}
            GradientStop {position:1;color:"#a511090d"}
        }
    }
    Rectangle {
        anchors.fill:parent
        gradient:Gradient {
            GradientStop {position:0;color:"#e610080e"}
            GradientStop {position:.32;color:"#0014090c"}
            GradientStop {position:.65;color:"#0013090c"}
            GradientStop {position:1;color:"#fb0f080c"}
        }
    }

    Item {
        id: header
        x:tour.edge; width:tour.width-2*x; height: Math.max(44,48*tour.unit)
        y:Math.max(12,Math.min(tour.height*.05,55))
        Row {
            id:brand
            anchors.verticalCenter:parent.verticalCenter
            spacing:14*tour.unit
            Mark { width:34*tour.unit; ink:tour.gold; anchors.verticalCenter:parent.verticalCenter }
            Caption {
                anchors.verticalCenter:parent.verticalCenter
                text:"DVG OS";font.family:Hub.tech
                font.letterSpacing:3*tour.unit;font.pixelSize:Math.round(18*tour.unit);color:tour.gold
            }
            Rectangle {
                visible:header.width>705
                anchors.verticalCenter:parent.verticalCenter
                width:1;height:20*tour.unit;color:Qt.alpha(tour.gold,.36)
            }
            Caption {
                visible:header.width>705
                anchors.verticalCenter:parent.verticalCenter
                text:"PRIMEROS PASOS";font.pixelSize:Math.round(13*tour.unit)
                font.letterSpacing:2.5*tour.unit;color:Hub.muted
            }
        }
        Row {
            anchors.right:parent.right; anchors.verticalCenter:parent.verticalCenter
            spacing:10
            WelcomeButton {
                visible:header.width>380
                flat:true;glyph:"restart";unit:tour.unit;tip:"Repetir la animación"
                accent:tour.gold;onClicked:tour.restart()
            }
            WelcomeButton {
                flat:true;glyph:tour.paused?"play":"pause";unit:tour.unit
                tip:tour.paused?"Reanudar la animación":"Pausar la animación"
                accent:tour.gold;onClicked:tour.paused=!tour.paused
            }
            WelcomeButton {
                flat:true;unit:tour.unit;glyph:"close";accent:tour.gold
                label:header.width>345 ? (lesson.last ? "Cerrar" : "Omitir") : ""
                tip:lesson.last ? "Cerrar recorrido · Esc" : "Omitir recorrido · Esc"
                onClicked:Hub.close()
            }
        }
    }

    Flickable {
        id:stage
        anchors { left:parent.left; right:parent.right; top:header.bottom; bottom:chapters.top }
        anchors.topMargin:8; anchors.bottomMargin:8
        contentWidth:width
        contentHeight:Math.max(height,body.height)
        interactive:contentHeight>height+1
        boundsBehavior:Flickable.StopAtBounds
        clip:interactive
        QQC.ScrollBar.vertical: QQC.ScrollBar { policy: stage.interactive ? QQC.ScrollBar.AsNeeded : QQC.ScrollBar.AlwaysOff }
        Item {
            id: body
            width:Math.min(tour.stacked ? 660 : 1540,tour.width*.84)
            height:tour.stacked ? serpent.height+lesson.height+20 : Math.max(serpent.height,lesson.height)+16
            x:(stage.width-width)/2; y:(stage.contentHeight-height)/2
            FireSerpent {
                id:serpent
                width:tour.stacked ? Math.min(body.width,Math.max(225,stage.height-lesson.height-20),548) :
                       Math.min(body.width*.497, Math.max(280,stage.height-28))
                height:width
                x:tour.stacked ? (body.width-width)/2 : (body.width*.48-width)/2
                y:tour.stacked ? 0 : (body.height-height)/2
                accent:tour.gold
                moving: !tour.paused
                glyph: tour.step===0 && tour.choice===0 || tour.step===5 ? "" : lesson.icon
                numeral: tour.step===2 ? String(tour.choice+1).padStart(2,"0") : ""
                seal: tour.step===5 || tour.step===1
            }
            WelcomeLesson {
                id:lesson
                property real lift:0
                width:tour.stacked ? body.width : body.width*.461
                height:implicitHeight
                x:body.width-width
                y:(tour.stacked ? serpent.height+5 : (body.height-height)/2)+lift
                unit:tour.unit
                step:tour.step
                section:tour.steps[step]
                choices:tour.choices
                accent:tour.gold
                onSelect:number=>tour.choose(number)
                onNext:tour.advance()
                onPrevious:tour.jump(tour.step-1)
            }
        }
    }

    Item {
        id:chapters
        anchors.bottom:parent.bottom
        anchors.bottomMargin:Math.max(10,Math.min(60,tour.height*.049))
        anchors.horizontalCenter:parent.horizontalCenter
        width:Math.min(1140*tour.unit,tour.width-2*tour.edge)
        height:Math.max(55,60*tour.unit)
        readonly property real cell:width/tour.steps.length
        Repeater {
            model:tour.steps
            delegate:Item {
                id:part
                required property int index
                required property string modelData
                readonly property bool current:tour.step===index
                readonly property bool before:tour.step>index
                readonly property bool highlight:current || hover.containsMouse || activeFocus
                x:chapters.cell*index; width:chapters.cell; height:chapters.height
                activeFocusOnTab:true
                Accessible.role:Accessible.PageTab
                Accessible.name:modelData
                Accessible.selected:current
                Accessible.onPressAction:tour.jump(index)
                Keys.onReturnPressed:tour.jump(index)
                Keys.onEnterPressed:tour.jump(index)
                Keys.onSpacePressed:tour.jump(index)
                Rectangle {
                    visible:part.index<tour.steps.length-1
                    x:parent.width/2+16;y:15; width:Math.max(0,parent.width-32); height:1
                    color:Qt.alpha(tour.gold,part.before?.67:.26)
                }
                Rectangle {
                    anchors.horizontalCenter:parent.horizontalCenter
                    y:15-height/2; width:part.highlight?15:10; height:width
                    rotation:45
                    border.width:1
                    border.color:Qt.alpha(tour.gold,part.current||part.highlight||part.before?1:.55)
                    color:part.before?tour.gold:"transparent"
                    Rectangle {
                        anchors.centerIn:parent; width:9; height:9
                        color:Hub.red;visible:part.current
                    }
                }
                Caption {
                    width:parent.width-2
                    y:31;anchors.horizontalCenter:parent.horizontalCenter
                    text:chapters.cell>=92 ? part.modelData : String(part.index+1).padStart(2,"0")
                    font.pixelSize:Math.round(15*tour.unit);font.weight:part.current?Font.DemiBold:Font.Normal
                    fontSizeMode:Text.HorizontalFit;minimumPixelSize:11
                    horizontalAlignment:Text.AlignHCenter
                    color:part.highlight ? tour.gold : Hub.muted
                }
                Rectangle {
                    anchors.fill:parent;visible:part.activeFocus;radius:10
                    color:"transparent";border.color:Hub.pale;border.width:2
                }
                HintArea {
                    id:hover
                    tip:chapters.cell<92 ? part.modelData : ""
                    onClicked:tour.jump(part.index)
                }
            }
        }
    }
}
