import QtQuick
import QtQuick.Controls
import "../"

Button {
    id: button
    font.family: ThemeBackend.fontFamily
    font.pixelSize: Scaler.s(13)
    padding: Scaler.s(11)
    background: Rectangle {
        radius: Scaler.s(8)
        color: button.down ? DvgEstilo.carmin : button.hovered ? ThemeBackend.surface1 : ThemeBackend.surface0
        border.color: button.activeFocus ? ThemeBackend.text : DvgEstilo.oro
        border.width: button.activeFocus ? 2 : 1
        opacity: button.enabled ? 1 : 0.45
    }
    contentItem: Text { text: button.text; color: ThemeBackend.text; font: button.font; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
}
