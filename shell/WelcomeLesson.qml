// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

Item {
    id: lesson
    required property int step
    required property real unit
    required property var choices
    readonly property int choice: choices[step]
    required property color accent
    required property string section
    readonly property bool narrow: width < 454*unit
    readonly property bool first: step===0
    readonly property bool last: step===5
    readonly property bool preview: step===1 && choice!==Hub.theme
    readonly property var names: Hub.paletteNames
    readonly property var labels: [
        ["Inicio","Aplicaciones","Jarvis"], names, ["1","2","3","4","5","6"],
        ["Wi-Fi","Bluetooth","Teléfono"], ["Recorte","Pantalla","Ventana"],
        ["Ajustes","Atajos","Música"]
    ]
    readonly property var icons: [
        ["house","grid","voice"], [], [], ["wifi","bt","phone"],
        ["crop","monitor","window"], ["sliders","keyboard","music"]
    ]
    readonly property string icon: icons[step][choice] || ""
    readonly property string heading: [
        "Xiuhcóatl","Hazlo tuyo","Tus espacios","Conecta tu equipo","Captura y graba","Todo listo"
    ][step]
    readonly property string intro: [
        "La serpiente de fuego cobra vida.",
        "Prueba un color para tu escritorio.",
        "Elige un espacio para ver sus atajos.",
        "Super + B abre el centro de control.",
        "Pulsa Impr Pant y elige entre foto y video.",
        "Elige qué quieres explorar después."
    ][step]
    readonly property string explanation: {
        // Read the step and its selection together when switching between
        // lessons with different numbers of choices.
        const picked=choices[step]
        switch (step) {
        case 0: return [
            "Pulsa Alt + F1 para ver Órbita. Vuelve a pulsarlo para regresar a tus ventanas.",
            "Con Alt + F2 abre el cajón de aplicaciones. Escribe un nombre para buscar y pulsa Intro para abrirlo.",
            "Si tienes Jarvis, haz clic derecho en su aplicación y vincúlala a la esfera. Luego pulsa la esfera para abrirlo."
        ][picked]
        case 1: return "Cambia el fondo con Super + W. Para mover los widgets, abre Apariencia desde Ajustes con Super + H."
        case 2: return "Super + "+(picked+1)+" te lleva al espacio "+(picked+1)+". Con Super + Mayús + "+(picked+1)+" envías allí la ventana activa."
        case 3: return [
            "Abre Conexiones de red con Super + N. Elige tu Wi-Fi o revisa el enlace por cable en Ethernet.",
            "Abre Bluetooth en la barra y pulsa Emparejar. Comprueba el código en ambos equipos. En Gestionar dispositivos puedes cambiar el nombre o volver a conectar.",
            "Con ambos equipos en la misma red, vincúlalos con KDE Connect. Abre Ajustes → Teléfono para compartir archivos."
        ][picked]
        case 4: return [
            "Arrastra para marcar una zona.",
            "Elige el monitor que quieres capturar.",
            "Elige una ventana con el puntero."
        ][picked]+" Si grabas, pulsa Impr Pant otra vez para detener y guardar el video."
        default: return [
            "Pulsa Super + H y selecciona Bienvenida a Xiuhcóatl para repetir el recorrido.",
            "Pulsa Super + F1 para ver todos los atajos. Super es la tecla que suele llevar el logotipo de Windows.",
            "Con música en reproducción, pulsa Super + M para elegir el reproductor o controla el disco desde Órbita."
        ][picked]
        }
    }
    signal select(int number)
    signal next()
    signal previous()

    implicitHeight: 450*unit
    Caption {
        id: overline
        text: lesson.first ? "Bienvenido a" : lesson.last ? "DVG OS" : lesson.section.toUpperCase()
        color: lesson.accent
        font.family: lesson.first ? "Noto Serif Display" : "Fira Sans"
        font.italic: lesson.first
        font.weight: lesson.first ? Font.Medium : Font.DemiBold
        font.letterSpacing: lesson.first ? 0 : 3*lesson.unit
        font.pixelSize: Math.round((lesson.first?33:15)*lesson.unit)
        height: 51*lesson.unit
    }
    Caption {
        y: 43*lesson.unit; width: parent.width; height: 105*lesson.unit
        font.family:"Noto Serif Display"
        font.weight: Font.DemiBold
        font.pixelSize: Math.round((lesson.first?87:68)*lesson.unit)
        font.letterSpacing: -1.5*lesson.unit
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 26
        text:lesson.heading;color:Hub.pale
        Accessible.role: Accessible.Heading
    }
    Caption {
        y: 158*lesson.unit; width: parent.width; height: 57*lesson.unit
        verticalAlignment:Text.AlignTop
        text:lesson.intro; font.pixelSize: Math.round(21*lesson.unit)
        font.weight:Font.Normal; color:lesson.first ? lesson.accent : Hub.pale
        wrapMode: Text.WordWrap
    }
    Row {
        id: topics
        y: 227*lesson.unit
        width: parent.width
        spacing: lesson.step===1 ? 7 : 10
        Repeater {
            model: lesson.labels[lesson.step]
            delegate: WelcomeButton {
                id: optionButton
                required property int index
                required property string modelData
                readonly property bool swatch: lesson.step===1
                width: (topics.width-(topics.spacing*(lesson.labels[lesson.step].length-1)))/lesson.labels[lesson.step].length
                height: Math.max(46,54*lesson.unit)
                unit: lesson.unit
                option: true
                selected: lesson.choice===index
                label: swatch ? "" : modelData
                compact: lesson.narrow
                accent: swatch ? Hub.palette[index] : lesson.accent
                glyph: lesson.icons[lesson.step][index] || ""
                Accessible.name: lesson.step===2 ? "Espacio "+modelData : modelData
                onClicked: lesson.select(index)
                Row {
                    anchors.centerIn:parent
                    visible: optionButton.swatch; spacing: 7
                    Rectangle {
                        width: Math.round(23*lesson.unit); height: width; radius: width/2
                        gradient: Gradient {
                            GradientStop {position:0;color:optionButton.accent}
                            GradientStop {position:1;color:Hub.highlights[optionButton.index] || Hub.red}
                        }
                        Glyph {
                            anchors.centerIn: parent
                            visible: optionButton.selected
                            width: parent.width*.75; ink:Hub.ink; weight:2.8;name:"check"
                        }
                    }
                    Caption {
                        visible: !lesson.narrow && topics.width>=548*lesson.unit
                        anchors.verticalCenter:parent.verticalCenter
                        text:optionButton.modelData;font.pixelSize:Math.round(14*lesson.unit)
                        color:optionButton.selected?optionButton.accent:Hub.pale
                    }
                }
            }
        }
    }
    Caption {
        y: 297*lesson.unit; width: parent.width; height: 89*lesson.unit
        verticalAlignment: Text.AlignTop
        text: lesson.explanation
        wrapMode:Text.WordWrap
        font.pixelSize: Math.round(18*lesson.unit)
        color:"#e1cfc2";font.weight:Font.Normal;lineHeight:1.2
    }
    Row {
        y: 396*lesson.unit;spacing:14*lesson.unit
        WelcomeButton {
            anchors.verticalCenter:parent.verticalCenter
            visible: !lesson.first
            unit: lesson.unit
            accent: lesson.accent
            label: lesson.width<382*lesson.unit?"":"Atrás"; glyph:"back"
            Accessible.name:"Atrás"
            onClicked:lesson.previous()
        }
        WelcomeButton {
            primary:true;glyph:"forward";unit:lesson.unit;accent:lesson.accent
            label: lesson.first ? "Comenzar" : lesson.last ? "Ver Inicio" :
                   lesson.preview ? "Aplicar "+lesson.names[lesson.choice]+" y seguir" : "Siguiente"
            onClicked:lesson.next()
        }
    }
}
