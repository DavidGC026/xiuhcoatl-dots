// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC

Rectangle {
    id:form
    required property var radio
    readonly property string kind:radio.prompt?.kind || ""
    readonly property bool passkey:kind==="RequestPasskey"
    readonly property bool input:passkey || kind==="RequestPinCode"
    readonly property bool renaming:radio.confirmation==="rename"
    readonly property bool display:kind.startsWith("Display")
    readonly property bool compare:kind==="RequestConfirmation"
    readonly property bool destructive:["off","disconnect","forget","untrust"].includes(radio.confirmation)
    readonly property bool validName:!!field.text.trim() && !/[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]/.test(field.text)
    readonly property bool canAccept:!radio.canceling && (renaming ? validName : !!radio.confirmation ||
        (!!kind && !display && (!input || (passkey?/^[0-9]{1,6}$/:/^[ -~]{1,16}$/).test(field.text))))
    readonly property string label:({
        pair:"Emparejar",disconnect:"Desconectar",off:"Apagar",forget:"Olvidar",
        rename:"Guardar",trust:"Autorizar",untrust:"Retirar",unblock:"Desbloquear"
    })[radio.confirmation] || (compare?"Coincide":input?"Enviar":"Permitir")
    function accept() {
        if (!visible || !canAccept) return
        if (radio.prompt) radio.answer(field.text)
        else radio.approve(renaming ? field.text.trim() : "")
        field.clear()
    }
    function reset() {
        field.clear()
        if (!visible) return
        if (renaming) field.text=radio.name(radio.selected)
        Qt.callLater(function(){
            if (!form.visible) return
            if (form.input || form.renaming) { field.forceActiveFocus(); field.selectAll() }
            else if (cancel.visible) cancel.forceActiveFocus()
        })
    }
    onKindChanged:reset()
    onVisibleChanged:reset()
    onRenamingChanged:reset()
    implicitHeight:body.implicitHeight+32
    border.color:destructive?"#995046":Hub.line
    radius:18;color:Qt.alpha(Hub.gold,.035)
    Column {
        id:body
        x:16;y:16;width:parent.width-32;spacing:11
        Row {
            width:parent.width;spacing:9
            Glyph {
                width:21;name:form.renaming?"pencil":form.destructive?"lock":"shield"
                ink:form.destructive?"#ff98a5":Hub.gold
                anchors.verticalCenter:parent.verticalCenter
            }
            Caption {
                width:parent.width-31
                text:form.radio.canceling?"Cancelando…":form.compare?"Confirmar código":form.display?"Código de emparejamiento":
                    form.input?"Escribir código":form.renaming?"Cambiar nombre":form.kind?"Confirmar acceso":
                    form.radio.confirmation==="pair"?"Emparejar dispositivo":form.radio.confirmation==="off"?"Apagar Bluetooth":
                    form.radio.confirmation==="forget"?"Olvidar equipo":form.radio.confirmation==="trust"?"Equipo de confianza":
                    form.radio.confirmation==="untrust"?"Retirar confianza":form.radio.status || form.label
                font.pixelSize:19;color:Hub.pale;font.weight:Font.DemiBold
            }
        }
        Caption {
            width:parent.width;wrapMode:Text.WordWrap;color:Hub.muted
            font.pixelSize:15;text: {
                if (form.radio.canceling) return ""
                if (form.compare) return "Confirma solo si ves el mismo código en los dos equipos."
                if (form.input) return form.passkey?"Escribe el código numérico del otro equipo.":"Escribe el PIN del equipo."
                if (form.display) return "Teclea este código en el otro equipo y pulsa Intro."
                if (form.kind==="AuthorizeService") return "¿Permitir el acceso a este servicio de Bluetooth?"
                if (form.kind==="RequestAuthorization") return "¿Autorizar el emparejamiento con este equipo?"
                return ({
                    pair:"Comprueba que el nombre y la dirección coincidan con los del equipo que quieres conectar.",
                    disconnect:"¿Desconectar el equipo? Podrás volver a conectarlo desde Guardados.",
                    forget:"¿Olvidar el equipo? Para usarlo otra vez tendrás que emparejarlo de nuevo.",
                    off:"Se desconectarán todos los equipos, incluidos teclados y ratones.",
                    rename:"El nuevo nombre solo se verá en esta computadora.",
                    trust:"Este equipo podrá volver a conectarse sin pedirte permiso. Autorízalo solo si lo reconoces.",
                    untrust:"El equipo seguirá emparejado, pero podría pedir autorización al reconectar.",
                    unblock:"Se volverán a permitir las conexiones de este equipo."
                })[form.radio.confirmation] || (form.radio.operation==="pair"?"Acepta la solicitud en el otro equipo si aparece.":"")
            }
            visible:!!text
        }
        Caption {
            visible:!!text;width:parent.width;wrapMode:Text.WrapAnywhere;color:Hub.gold;font.pixelSize:14
            text:form.radio.prompt?.service || ""
        }
        Rectangle {
            visible:form.display || form.compare
            width:parent.width;height:76;radius:15
            color:Qt.tint(Hub.ink,Qt.alpha(Hub.red,.12))
            border.color:Qt.alpha(Hub.red,.5)
            Caption {
                anchors.centerIn:parent;width:parent.width-16
                text:form.radio.prompt?.code || ""
                font.family:Hub.tech;font.pixelSize:text.length>8?17:32;font.letterSpacing:4
                horizontalAlignment:Text.AlignHCenter;color:Hub.gold;wrapMode:Text.WrapAnywhere
            }
            Rectangle {
                visible:form.kind==="DisplayPasskey"
                width:(parent.width-24)*Math.min(6,form.radio.prompt?.entered || 0)/6
                x:12;y:parent.height-6;height:2;radius:1;color:Hub.gold
            }
        }
        QQC.TextField {
            id:field
            visible:form.input || form.renaming
            width:parent.width;height:45
            placeholderText:form.renaming?"Nombre del equipo":form.passkey?"Código numérico":"PIN"
            Accessible.name:placeholderText
            maximumLength:form.renaming?48:form.passkey?6:16
            echoMode:form.renaming?TextInput.Normal:TextInput.Password
            inputMethodHints:form.renaming?Qt.ImhNone:Qt.ImhSensitiveData|Qt.ImhNoPredictiveText|(form.passkey?Qt.ImhDigitsOnly:0)
            font.family:"Fira Sans";font.pixelSize:17;color:Hub.pale;placeholderTextColor:Hub.muted
            padding:12;selectByMouse:true;selectionColor:Hub.gold;selectedTextColor:Hub.ink
            background:Rectangle {radius:12;color:Hub.ink;border.color:field.activeFocus?Hub.gold:Hub.line}
            onAccepted:form.accept()
        }
        Row {
            visible:!!form.radio.confirmation || form.radio.operation==="pair"
            width:parent.width;spacing:9
            NetButton {
                id:cancel
                text:"Cancelar";width:Math.floor((parent.width-9)/2)
                enabled:!form.radio.canceling
                onClicked:form.radio.cancel()
            }
            NetButton {
                visible:!!form.radio.confirmation || (!!form.kind && !form.display)
                width:Math.floor((parent.width-9)/2)
                text:form.label;solid:true;destructive:form.destructive
                enabled:form.canAccept
                onClicked:form.accept()
            }
        }
    }
}
