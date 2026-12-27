import QtQuick
import QtQuick.Controls as QQC

Column {
    id:style
    spacing:12
    readonly property var colors:["#ffd881","#ffb175","#88dcff","#7ce8bd","#d5b1ff"]
    readonly property var accents:["#ee2347","#f56832","#408eff","#19a97e","#a05deb"]
    readonly property var labels:["DVG","Ámbar","Azul","Jade","Amatista"]
    readonly property int half:Math.floor((width-9)/2)
    component Label:Caption {
        color:Hub.muted;font.pixelSize:14;font.weight:Font.Medium
    }
    component Level:Item {
        id:level
        required property string label
        required property int from
        required property int to
        required property int current
        signal changed(int number)
        width:parent.width;height:55
        Caption {x:2;text:level.label}
        Caption {text:Math.round(slide.value)+" %";anchors.right:parent.right;color:Hub.gold}
        QQC.Slider {
            id:slide
            width:parent.width;from:level.from;to:level.to;stepSize:1;y:23;height:32
            value:level.current;horizontalPadding:1
            onMoved:level.changed(Math.round(value))
            Accessible.name:level.label
            background:Rectangle {
                x:slide.leftPadding;y:13;width:slide.availableWidth;height:6;radius:3;color:Hub.soft
                Rectangle {
                    radius:3;width:slide.visualPosition*parent.width;height:6
                    gradient:Gradient {
                        orientation:Gradient.Horizontal
                        GradientStop {position:0;color:Hub.red}
                        GradientStop {position:1;color:Hub.gold}
                    }
                }
            }
            handle:Rectangle {
                x:1+slide.visualPosition*(slide.availableWidth-width);anchors.verticalCenter:parent.verticalCenter
                width:slide.pressed?21:17;height:width;radius:width/2;color:Hub.gold;border.color:Hub.ink
            }
        }
    }
    Label {text:"Color del escritorio"}
    Row {
        spacing:7;width:parent.width
        Repeater {
            model:style.labels
            delegate:Rectangle {
                id:swatch
                required property int index
                required property string modelData
                readonly property bool chosen:Hub.theme===index
                width:Math.floor((style.width-28)/5);height:82;radius:16
                color:Qt.alpha(style.colors[index],chosen?.10:hit.containsMouse?.08:.02)
                border.color:chosen?Hub.gold:Qt.alpha(style.colors[index],.18)
                Accessible.role:Accessible.RadioButton;Accessible.name:modelData
                Accessible.checkable:true;Accessible.checked:chosen
                Accessible.onPressAction:Hub.options.theme=index
                activeFocusOnTab:true
                Keys.onSpacePressed:Hub.options.theme=index
                Rectangle {
                    anchors.horizontalCenter:parent.horizontalCenter;y:9;width:37;height:37;radius:19
                    gradient:Gradient {
                        GradientStop {position:0;color:style.colors[swatch.index]}
                        GradientStop {position:1;color:style.accents[swatch.index]}
                    }
                    Glyph {visible:swatch.chosen;anchors.centerIn:parent;name:"check";width:22;ink:"#10080b";weight:2.7}
                }
                Caption {
                    y:49;width:parent.width;height:25;text:swatch.modelData
                    font.pixelSize:14;fontSizeMode:Text.HorizontalFit;minimumPixelSize:11
                    horizontalAlignment:Text.AlignHCenter;color:swatch.chosen?Hub.gold:Hub.muted
                }
                MouseArea {
                    id:hit;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                    onClicked:Hub.options.theme=swatch.index
                }
            }
        }
    }
    Level {label:"Opacidad de los paneles";current:Hub.options.opacity;from:66;to:100;onChanged:n=>Hub.options.opacity=n}
    Level {label:"Tamaño del dock";current:Hub.options.dockSize;from:75;to:125;onChanged:n=>Hub.options.dockSize=n}
    Label {text:"Posición de los widgets"}
    Row {
        width:parent.width;spacing:9
        LineItem {
            width:style.half;glyph:"clock";title:"Reloj"
            detail:Hub.options.clockCorner==="left"?"Arriba a la izquierda":"Arriba a la derecha"
            onClicked:Hub.options.clockCorner=Hub.options.clockCorner==="left"?"right":"left"
        }
        LineItem {
            width:style.half;glyph:"chip";title:"Indicadores"
            detail:Hub.options.swapWidgets?"A la izquierda":"A la derecha"
            onClicked:Hub.options.swapWidgets=!Hub.options.swapWidgets
        }
    }
    LineItem {
        title:"Almacenamiento arriba";detail:active?"Disco y memoria":"Memoria y disco"
        glyph:"disk";toggle:true;active:Hub.options.flipMeters;onClicked:Hub.options.flipMeters=!active
    }
    LineItem {
        title:"Música en Órbita";glyph:"music";toggle:true;active:Hub.options.orbMusic
        detail:active?"Portada, progreso y controles en la esfera":"Mostrar la esfera habitual"
        onClicked:Hub.options.orbMusic=!active
    }
    LineItem {
        visible:Hub.options.orbMusic
        title:"Pulso musical";glyph:"voice";toggle:true;active:Hub.options.musicPulse
        detail:active?"Reaccionar al nivel de la salida de audio":"Solo movimiento del disco"
        onClicked:Hub.options.musicPulse=!active
    }
    LineItem {
        title:"Estados de Órbita";detail:"Jarvis, grabación y transferencias de Tanatl"
        glyph:"orb";toggle:true;active:Hub.options.orbSignals;onClicked:Hub.options.orbSignals=!active
    }
    LineItem {
        title:"Reposo de la esfera";detail:"Movimiento mínimo al 18 % sin cargador"
        glyph:"moon";toggle:true;active:Hub.options.orbRest;onClicked:Hub.options.orbRest=!active
    }
    LineItem {
        title:"Editar esfera y aplicaciones";glyph:"sliders";onClicked:Hub.act(["personalizar"])
    }
    Chip {
        anchors.horizontalCenter:parent.horizontalCenter;glyph:"restart";text:"Restablecer apariencia"
        onClicked:{
            const p=Hub.options
            p.theme=0;p.opacity=97;p.dockSize=100;p.clockCorner="right"
            p.swapWidgets=false;p.flipMeters=false;p.orbSignals=true;p.orbRest=true
            p.orbMusic=true;p.musicPulse=true
        }
    }
}
