import QtQuick
import QtQuick.Layouts
import "../"

Text {
    color: ThemeBackend.text
    font.family: ThemeBackend.fontFamily
    font.pixelSize: Scaler.s(14)
    wrapMode: Text.Wrap
    textFormat: Text.PlainText
    Layout.fillWidth: true
}
