import QtQuick
import QtQuick.Shapes

Item {
    id: symbol
    property string name: ""
    property color ink: "#ffd881"
    property real weight: 1.7
    property bool solid: false
    property real batteryLevel: -1
    implicitWidth: 24
    implicitHeight: width
    readonly property string strokes: {
        switch (name) {
        case "house": return "M2.5 11L12 3L21.5 11M5 10V21H10V14H14V21H19V10"
        case "plus": return "M5 12H19M12 5V19"
        case "search": return "M17 10.5 A6.8 6.8 0 1 1 3.4 10.5 A6.8 6.8 0 1 1 17 10.5 M15.6 15.5L21 21"
        case "close": return "M5.5 5.5L18.5 18.5M5.5 18.5L18.5 5.5"
        case "arrow": return "M6 18L18 6M7 6H18V17"
        case "back": return "M15.5 5L8.5 12L15.5 19"
        case "forward": return "M8.5 5L15.5 12L8.5 19"
        case "check": return "M4 12L9.5 17.5L20.5 6.5"
        case "sliders": return "M3 6H7M11 6H21M3 12H14M18 12H21M3 18H7M11 18H21 M11 6A2 2 0 1 1 7 6A2 2 0 1 1 11 6 M18 12A2 2 0 1 1 14 12A2 2 0 1 1 18 12 M11 18A2 2 0 1 1 7 18A2 2 0 1 1 11 18"
        case "updates": return "M3 12A9 9 0 1 0 6 5L3 8M3 3V8H8 M12 8V16 M8 12L12 16L16 12"
        case "phone": return "M7 2H17Q19 2 19 4V20Q19 22 17 22H7Q5 22 5 20V4Q5 2 7 2ZM10 5H14M11 19H13"
        case "shield": return "M12 2L20 5V11Q20 18 12 22Q4 18 4 11V5ZM8 12L11 15L16 9"
        case "history": return "M3 11A9 9 0 1 1 4 16M3 5V11H8M12 7V12L16 14"
        case "folder": return "M3 6Q3 4 5 4H10L13 7H20Q21 7 21 9V18Q21 20 19 20H5Q3 20 3 18Z"
        case "scissors": return "M8 7A3 3 0 1 1 2 7A3 3 0 1 1 8 7 M8 17A3 3 0 1 1 2 17A3 3 0 1 1 8 17 M7 9L21 20M7 15L21 4"
        case "share": return "M8 12A3 3 0 1 1 2 12A3 3 0 1 1 8 12 M21 5A3 3 0 1 1 15 5A3 3 0 1 1 21 5 M21 19A3 3 0 1 1 15 19A3 3 0 1 1 21 19 M8 11L15 6M8 13L15 18"
        case "chip": return "M6 5H18Q19 5 19 6V18Q19 19 18 19H6Q5 19 5 18V6Q5 5 6 5ZM9 9H15V15H9ZM8 2V5M12 2V5M16 2V5M8 19V22M12 19V22M16 19V22M2 8H5M2 12H5M2 16H5M19 8H22M19 12H22M19 16H22"
        case "disk": return "M4 6C4 1.8 20 1.8 20 6V18C20 22.2 4 22.2 4 18ZM4 6C4 10.2 20 10.2 20 6M4 12C4 16.2 20 16.2 20 12"
        case "battery":
        case "battery-charging":
            return "M4 6H17Q19 6 19 8V16Q19 18 17 18H4Q2 18 2 16V8Q2 6 4 6ZM22 10V14"
                 + (name==="battery-charging" ? "M31 4L25 13H29L28 20L34 11H30Z" : "")
        case "bolt": return "M13 2L5 14H11L10 22L19 9H13Z"
        case "voice": return "M2 11V13M5.4 8V16M8.7 5V19M12 2V22M15.3 6V18M18.6 9V15M22 11V13"
        case "pin": return "M12 2.6L15.1 8.7L21.9 9.7L17 14.5L18.2 21.2L12 18L5.8 21.2L7 14.5L2.1 9.7L8.9 8.7Z"
        case "link": return "M9 8L6 8Q2 8 2 12Q2 16 6 16H9M15 8H18Q22 8 22 12Q22 16 18 16H15M7 12H17"
        case "grid": return "M3 3H6V6H3ZM10.5 3H13.5V6H10.5ZM18 3H21V6H18ZM3 10.5H6V13.5H3ZM10.5 10.5H13.5V13.5H10.5ZM18 10.5H21V13.5H18ZM3 18H6V21H3ZM10.5 18H13.5V21H10.5ZM18 18H21V21H18Z"
        case "android": return "M3 16.5Q3.5 8.4 12 8.4Q20.5 8.4 21 16.5ZM7.5 9L4.8 5M16.5 9L19.2 5"
        case "orb": return "M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12M2 17Q12 15 22 7"
        case "enter": return "M20 5V15H5M10 10L5 15L10 20"
        case "cloud": return "M7 18A4.5 4.5 0 0 1 7 9A6 6 0 0 1 18.5 11A3.5 3.5 0 0 1 18 18Z"
        case "wifi": return "M2 8Q12 -0.5 22 8 M5.6 12Q12 6.5 18.4 12 M9 16Q12 13.5 15 16 M11.8 19.7H12.2"
        case "offline": return "M2 2L22 22 M2 8Q4 6 6 6 M10 4Q17 3.5 22 8 M5.6 12Q8 10 10 10 M14 9.5Q16 10 18.4 12 M9 16Q12 13.5 15 16 M11.8 19.7H12.2"
        case "ethernet": return "M3 4H21V16H3Z M8 20H16 M12 16V20 M7 12V9 M12 12V7 M17 12V10"
        case "headphones": return "M3 15V12A9 9 0 0 1 21 12V15 M3 14Q3 13 5 13H8V21H6Q3 21 3 18ZM21 14Q21 13 19 13H16V21H18Q21 21 21 18Z"
        case "speaker": return "M6 2H18Q20 2 20 4V20Q20 22 18 22H6Q4 22 4 20V4Q4 2 6 2Z M12 6H12.1 M16 14A4 4 0 1 1 8 14A4 4 0 1 1 16 14Z"
        case "mouse": return "M5 9A7 7 0 0 1 19 9V15A7 7 0 0 1 5 15Z M12 6V10"
        case "gamepad": return "M6 6Q3 6 2 14L1.6 17Q2 22 8 16H16Q22 22 22.4 17L22 14Q21 6 18 6Z M6 11H10M8 9V13M15 12H15.1M18 10H18.1"
        case "radar": return "M21 12A9 9 0 1 1 12 3M17 12A5 5 0 1 1 12 7 M12 12L20 4"
        case "bt": return "M5 6L18 17L12 22V2L18 7L5 18"
        case "volume": return "M3 9H7L12 5V19L7 15H3Z M16 8Q20 12 16 16 M19 5Q26 12 19 19"
        case "mute": return "M3 9H7L12 5V19L7 15H3Z M16 9L22 15 M22 9L16 15"
        case "sun": return "M12 7A5 5 0 1 0 12.01 7Z M12 1V3 M12 21V23 M1 12H3 M21 12H23 M4 4L5.5 5.5 M18.5 18.5L20 20 M4 20L5.5 18.5 M18.5 5.5L20 4"
        case "bell": return "M4 17H20L18 13V9A6 6 0 0 0 6 9V13Z M10 20Q12 22.5 14 20 M12 2V3"
        case "moon": return "M21 15A9 9 0 0 1 9 3A9.5 9.5 0 1 0 21 15Z"
        case "power": return "M12 2V12M6.4 5.5A9 9 0 1 0 17.6 5.5"
        case "lock": return "M5 10H19V21H5Z M8 10V7A4 4 0 0 1 16 7V10 M12 14V17"
        case "logout": return "M10 3H4V21H10 M9 12H21L17 8M21 12L17 16"
        case "restart": return "M3 12A9 9 0 1 1 6 18.7M3 4V12H10"
        case "coffee": return "M3 9H17V13A6 6 0 0 1 11 19H9A6 6 0 0 1 3 13Z M17 10H19A3 3 0 0 1 19 16H17 M3 22H17M7 3L8 5M12 3L13 5"
        case "calendar": return "M4 5H20V21H4Z M8 3V7M16 3V7M4 10H20 M8 14H10M14 14H16 M8 17H10"
        case "music": return "M9 17V6L20 3V15 M9 10L20 7 M9 17A3.5 2.8 0 1 0 9 17.1 M20 15A3.5 2.8 0 1 0 20 15.1"
        case "shuffle": return "M3 6H5Q8 6 10 9M14 15Q16 18 19 18H21M18 15L21 18L18 21M3 18H5C12 18 12 6 19 6H21M18 3L21 6L18 9"
        case "repeat": return "M3 11V9Q3 6 6 6H20M17 3L20 6L17 9M21 13V15Q21 18 18 18H4M7 15L4 18L7 21"
        case "repeat-one": return "M3 11V9Q3 6 6 6H20M17 3L20 6L17 9M21 13V15Q21 18 18 18H4M7 15L4 18L7 21 M10.5 11L12.5 9.5V14.5"
        case "play": return "M7 4L20 12L7 20Z"
        case "pause": return "M6 5H9V19H6ZM15 5H18V19H15Z"
        case "previous": return "M18 5L8 12L18 19Z M5 5V19"
        case "next": return "M6 5L16 12L6 19Z M19 5V19"
        case "wallpaper": return "M3 4H21V20H3ZM3 16L9 10L14 15L17 12L21 16 M15.5 8A1.5 1.5 0 1 0 15.51 8"
        case "clipboard": return "M8 5H5V21H19V5H16 M9 3H15V7H9ZM9 12H15M9 16H13"
        case "crop": return "M3 8V4H7M11 4H13M17 4H21V8M21 12V14M21 17V20H17M13 20H11M7 20H3V16M3 12V10"
        case "monitor": return "M3 4H21V17H3ZM12 17V21M8 21H16"
        case "window": return "M3 4H21V20H3ZM3 9H21M6 6.5H6.2M9 6.5H9.2"
        case "film": return "M3 6H15V18H3ZM15 10L21 6V18L15 14Z"
        case "pencil": return "M4 16L16.8 3.2Q18 2 19.2 3.2L21 5Q22 6 20.8 7.2L8 20L3 21ZM14.5 5.5L18.5 9.5"
        case "mic": return "M9 5A3 3 0 0 1 15 5V12A3 3 0 0 1 9 12ZM5 11V12A7 7 0 0 0 19 12V11M12 19V22M9 22H15"
        case "shutter": return "M12 2A10 10 0 1 0 12.01 2ZM8 2.9L13 11M19.7 5.6L15 13.8M20.5 17H11M15.7 21.2L11 13M4.1 18L9 10.5M3.4 7H13"
        case "camera": return "M2 7H7L9 4H15L17 7H22V20H2Z M12 9A4 4 0 1 0 12.01 9Z"
        case "record": return "M12 3A9 9 0 1 0 12.01 3Z M12 8A4 4 0 1 0 12.01 8Z"
        case "stop": return "M5 5H19V19H5Z"
        case "drop": return "M9 5L19 15L17 17L6 20L4 18L7 8ZM13 8L18 3L21 6L16 11"
        case "keyboard": return "M2 5H22V19H2Z M6 9H6.2 M10 9H10.2 M14 9H14.2 M18 9H18.2 M6 12H6.2 M10 12H10.2 M14 12H14.2 M18 12H18.2 M8 15H16"
        case "clock": return "M12 2A10 10 0 1 0 12.01 2Z M12 6V12L16 14"
        case "more": return "M5 12H5.1 M12 12H12.1M19 12H19.1"
        case "down": return "M6 9L12 15L18 9"
        case "up": return "M6 15L12 9L18 15"
        case "trash": return "M3 6H21M9 3H15M6 6L7 21H17L18 6M10 10V17M14 10V17"
        default: return ""
        }
    }
    Shape {
        width: symbol.name==="battery-charging" ? 36 : 24
        height: 24
        anchors.centerIn: parent
        scale: Math.min(symbol.width/width,symbol.height/height)
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: symbol.ink
            fillColor: symbol.solid ? symbol.ink : "transparent"
            strokeWidth: symbol.weight
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
            PathSvg { path: symbol.strokes }
        }
        Rectangle {
            objectName:"batteryFill"
            visible:symbol.batteryLevel>0 && (symbol.name==="battery" || symbol.name==="battery-charging")
            x:4; y:8; height:8; radius:0.8
            width:visible ? Math.max(1,13*Math.min(100,symbol.batteryLevel)/100) : 0
            color:symbol.ink
        }
    }
}
