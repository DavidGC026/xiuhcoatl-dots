// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC
import Quickshell.Networking

Column {
    id: form
    required property var netModel
    signal advanced()
    readonly property var target: netModel.target
    readonly property bool busy: netModel.busy
    readonly property string action: netModel.pane
    readonly property bool destructive: ["disconnect","off","forget"].includes(action)
    readonly property bool canForget: netModel.wireless && !!target?.known && !target?.connected && action!=="forget"
    spacing:10
    function apply() {
        if (busy || !visible) return
        if (action === "advanced") { advanced(); return }
        netModel.submit(keyField)
    }
    function focusKey() {
        if (form.visible && form.action === "key" && !form.busy) keyField.forceActiveFocus()
    }
    Connections {
        target:form.netModel
        function onClearKey() { keyField.clear() }
        function onPaneChanged() {
            if (form.action === "key") Qt.callLater(form.focusKey)
            else keyField.clear()
        }
        function onBusyChanged() {
            if (!form.busy && form.action === "key") Qt.callLater(form.focusKey)
        }
    }
    Caption {
        width:parent.width;font.pixelSize:19;font.weight:Font.DemiBold
        wrapMode:Text.WrapAnywhere
        text: form.action === "off" || !form.target ? "Wi-Fi" : form.target.name
    }
    Caption {
        width:parent.width;wrapMode:Text.WordWrap;color:Hub.muted;font.pixelSize:15;font.weight:Font.Normal
        text: {
            if (form.busy) {
                const tasks={join:"Conectando…",disconnect:"Desconectando…",on:"Encendiendo Wi-Fi…",
                             off:"Apagando Wi-Fi…",forget:"Olvidando la red…"}
                return tasks[form.netModel.operation] || "Esperando la respuesta de la red…"
            }
            if (form.action === "off") return "Al apagar el Wi-Fi puedes perder el acceso remoto a este equipo."
            if (form.action === "disconnect") return "Al desconectar esta red puedes perder el acceso remoto a este equipo."
            if (form.action === "forget") return "Se eliminarán los perfiles guardados de esta red en este equipo."
            if (form.action === "advanced") return "Esta red requiere otra configuración. Ábrela en el editor de conexiones."
            if (!form.netModel.wireless) return "Conectar por cable mediante Ethernet."
            const empty = form.target?.security === WifiSecurityType.Open
            const hint = empty ? "Red abierta, sin cifrado." : form.netModel.label(form.target)
            return hint + (form.netModel.linked ? "  ·  Cambiar de red puede interrumpir el acceso remoto." : "")
        }
    }
    Column {
        spacing:6; width:parent.width
        visible:form.action==="key" && !form.busy
        Caption {text:"Contraseña de Wi-Fi";font.pixelSize:14;color:Hub.gold}
        QQC.TextField {
            id:keyField
            width:parent.width; height:46
            Accessible.name:"Contraseña de Wi-Fi"
            echoMode:TextInput.Password; passwordMaskDelay:0
            inputMethodHints:Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            selectByMouse:true; color:Hub.pale
            font.family:"Fira Sans";font.pixelSize:17
            leftPadding:13; rightPadding:13
            background:Rectangle {
                radius:13; color:Hub.ink
                border.color:keyField.activeFocus?Hub.gold:Hub.line
            }
            onAccepted:form.apply()
        }
    }
    Caption {
        width:parent.width;visible:!!form.netModel.message; text:form.netModel.message
        wrapMode:Text.WordWrap;color:"#ff98a5";font.pixelSize:14
        Accessible.role:Accessible.AlertMessage
    }
    Flow {
        width:parent.width; spacing:8
        visible:!form.busy
        NetButton {
            text:"Cancelar";onClicked:form.netModel.reset()
        }
        NetButton {
            visible:form.canForget
            glyph:"trash";tip:"Olvidar esta red";destructive:true
            onClicked:{form.netModel.message="";form.netModel.pane="forget"}
        }
        NetButton {
            text:({off:"Apagar Wi-Fi",disconnect:"Desconectar",forget:"Olvidar",advanced:"Abrir editor"})[form.action] || "Conectar"
            solid:true;destructive:form.destructive
            enabled:!form.netModel.changing && (form.action!=="key" || !!keyField.text)
            onClicked:form.apply()
        }
    }
}
