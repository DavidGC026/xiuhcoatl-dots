// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Quickshell.Io
import Quickshell.Bluetooth

// La hoja puede cerrarse mientras BlueZ pide un código. El modelo vive en Hub
// para poder cancelar el diálogo y liberar nuestra sesión de búsqueda.
Item {
    id: radio
    visible: false
    property var adapter: null
    property bool opened: false
    readonly property bool powered: !!adapter?.enabled
    readonly property bool blocked: adapter?.state === BluetoothAdapterState.Blocked
    readonly property var devices: opened && powered ? (adapter?.devices?.values || []).filter(d=>!!d) : []
    readonly property var connected: devices.filter(d=>d.connected)
    readonly property var featured: connected.find(d=>level(d)>=0) || connected[0] || null
    readonly property var saved: devices.filter(d=>!d.connected && known(d) && !d.blocked)
    readonly property var blockedDevices: devices.filter(d=>!d.connected && d.blocked)
    readonly property var nearby: devices.filter(d=>!d.connected && !known(d) && !d.blocked)
    readonly property var sorted: pairingPage ? nearby : connected.concat(saved,blockedDevices)
    property bool pairingPage:false
    property var managed:null
    property int remaining:0
    readonly property var focusDevice: selected || managed || (pairingPage ? null : featured)
    property string operation: ""
    property string confirmation: ""
    property var selected: null
    property var prompt: null
    property string message: ""
    property bool failure: false
    property bool scanning: false
    property bool canceling: false
    readonly property bool busy: operation !== ""
    readonly property bool modal: busy || !!confirmation
    readonly property string status: ({
        connect:"Conectando…",disconnect:"Desconectando…",pair:"Emparejando…",
        rename:"Guardando nombre…",trust:"Autorizando…",untrust:"Quitando autorización…",unblock:"Desbloqueando…",
        forget:"Olvidando equipo…",on:"Encendiendo…",off:"Apagando…"
    })[operation] || ""
    signal requested(string action, var target, string value)
    signal answered(var answer)

    function known(d) { return !!(d?.paired || d?.bonded || d?.trusted) }
    function name(d) {
        return String(d?.name || d?.deviceName || d?.address || "Equipo Bluetooth")
            .replace(/[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]/g," ").trim() || "Equipo Bluetooth"
    }
    function glyph(d) {
        const icon = d?.icon || ""
        if (/headset|headphone|earbud/.test(icon)) return "headphones"
        if (/speaker|audio-card|audio-amplifier/.test(icon)) return "speaker"
        if (/mouse|touchpad/.test(icon)) return "mouse"
        if (/keyboard/.test(icon)) return "keyboard"
        if (/gam|joystick/.test(icon)) return "gamepad"
        if (/phone|tablet/.test(icon)) return "phone"
        if (/computer|display|video/.test(icon)) return "monitor"
        return "bt"
    }
    function level(d) {
        return d?.connected && d.batteryAvailable && d.battery>=0 && d.battery<=1 ? Math.round(d.battery*100) : -1
    }
    function note(text, failed=false) {
        message=text
        failure=failed
        clearNotice.restart()
    }
    function manage(d) {
        if (modal || (d && !devices.includes(d))) return
        stop()
        message=""
        pairingPage=false
        managed=d
    }
    function discover() {
        if (modal || !powered || !opened || pairingPage) return
        managed=null
        pairingPage=true
        scan()
    }
    function scan() {
        if (!opened || !powered || modal || scanning || scanner.running || blocked) return
        message=""
        remaining=30
        scanning=true
        if (Hub.lab) { requested("scan",adapter,""); return }
        scanner.command=[Hub.cli,"bluetooth","scan",adapter.dbusPath]
        scanner.running=true
    }
    function stop() {
        if (!scanning) return
        scanning=false
        if (Hub.lab) requested("stop",adapter,"")
        else if (scanner.running) scanner.write("{}\n")
    }
    function choose(d) {
        if (!opened || modal || !devices.includes(d)) return
        if (d.connected) ask("disconnect",d)
        else if (d.blocked) note("Este equipo está bloqueado. Revisa los ajustes avanzados.",true)
        else if (known(d)) start("connect",d)
        else ask("pair",d)
    }
    function power() {
        if (!adapter || blocked || modal) return
        if (powered && connected.length) ask("off",null)
        else start(powered ? "off" : "on",null)
    }
    function ask(action,d) {
        if (modal || !opened || !powered || (d && !devices.includes(d))) return
        stop()
        message=""
        selected=d
        confirmation=action
    }
    function approve(value="") {
        if (!confirmation || busy) return
        const action=confirmation
        confirmation=""
        start(action,selected,value)
    }
    function start(action,d,value="") {
        if (busy || worker.running || !opened || !adapter) return
        if (d ? !devices.includes(d) : !["on","off"].includes(action)) {
            cancel()
            note("El equipo ya no está disponible.",true)
            return
        }
        stop()
        message=""
        selected=d
        operation=action
        canceling=false
        if (Hub.lab) { requested(action,d || adapter,value); return }
        worker.command=[Hub.cli,"bluetooth",action,(d || adapter).dbusPath]
        worker.running=true
        if (action==="rename") worker.write(JSON.stringify(value)+"\n")
    }
    function answer(code) {
        if (!prompt || canceling || !opened || prompt.kind.startsWith("Display")) return
        const response={id:prompt.id,accept:true,code:code}
        prompt=null
        if (Hub.lab) answered(response)
        else if (worker.running) worker.write(JSON.stringify(response)+"\n")
    }
    function cancel() {
        confirmation=""
        prompt=null
        if (operation==="pair" && !canceling) {
            canceling=true
            if (Hub.lab) { answered({accept:false}); finish("Canceled") }
            else if (worker.running) worker.write("{}\n")
        }
        if (!busy) selected=null
    }
    function problem(reason) {
        if (reason==="MissingGio") return "Instala python-gobject para gestionar Bluetooth."
        if (["AuthenticationRejected","Rejected"].includes(reason)) return "El otro equipo rechazó el emparejamiento."
        if (["AuthenticationFailed","AuthenticationTimeout"].includes(reason)) return "Comprueba el código y vuelve a emparejar."
        if (["AuthenticationCanceled","Canceled"].includes(reason)) return "Emparejamiento cancelado."
        if (["NotAuthorized","AccessDenied"].includes(reason)) return "Tu sesión no tiene permiso para esta acción."
        if (reason==="NotReady") return "Comprueba que Bluetooth esté encendido."
        if (reason==="InProgress") return "Ya hay una operación en curso. Inténtalo en un momento."
        if (reason==="AlreadyExists") return "El equipo ya está emparejado."
        if (["DoesNotExist","UnknownObject"].includes(reason)) return "El equipo salió de alcance."
        if (operation==="connect") return "Acerca el equipo y vuelve a intentar la conexión."
        if (operation==="pair") return "Activa el modo de emparejamiento del equipo e inténtalo de nuevo."
        if (operation==="rename") return "No se pudo guardar el nombre. Prueba con otro más corto."
        return "No se completó la acción. Revisa Bluetooth en los ajustes."
    }
    function finish(reason) {
        const ok=({on:"Bluetooth encendido",off:"Bluetooth apagado",pair:"Equipo emparejado",connect:"Equipo conectado",
            rename:"Nombre actualizado",trust:"Reconexión autorizada",untrust:"Autorización retirada",unblock:"Equipo desbloqueado",
            disconnect:"Equipo desconectado",forget:"Equipo olvidado"})[operation]
        if (opened && !canceling && operation) {
            if (!reason && operation==="pair") {
                pairingPage=false
                managed=devices.includes(selected) ? selected : null
            }
            if (!reason && operation==="forget") managed=null
            note(reason ? problem(reason) : ok, !!reason)
        }
        operation=""
        selected=null
        prompt=null
        canceling=false
    }
    function receive(data) {
        if (!busy) return
        let msg
        try { msg=JSON.parse(data) } catch (_) { return }
        if (msg.event==="prompt" && opened && !canceling && operation==="pair") prompt=msg
        if (msg.event==="waiting") prompt=null
        if (msg.event==="error") finish(msg.reason || "Failed")
        if (msg.event==="done") finish("")
    }

    function resetPanel() {
        stop()
        cancel()
        message=""
        pairingPage=false
        managed=null
    }
    onOpenedChanged: if (!opened) resetPanel()
    onAdapterChanged:resetPanel()
    onPoweredChanged: if (!powered) resetPanel()
    onDevicesChanged: {
        if (managed && !devices.includes(managed)) managed=null
        if ((confirmation && confirmation!=="off" || operation==="pair") && !devices.includes(selected)) cancel()
    }
    Timer {
        running:radio.scanning
        interval:1000;repeat:true
        onTriggered:if (--radio.remaining<=0) {
            radio.stop()
            radio.note("Búsqueda terminada")
        }
    }
    Timer { id:clearNotice; interval:6000; onTriggered:radio.message="" }
    Process {
        id: scanner
        stdinEnabled:true
        stdout: SplitParser {
            onRead: data=>{
                if (!radio.scanning) return
                let msg
                try { msg=JSON.parse(data) } catch (_) { return }
                if (msg.event==="error") {
                    radio.scanning=false
                    radio.note(radio.problem(msg.reason),true)
                }
            }
        }
        onExited: code=>{
            if (radio.scanning && radio.opened)
                radio.note(code ? "No se pudo buscar equipos." : "Búsqueda terminada",!!code)
            radio.scanning=false
        }
    }
    Process {
        id:worker
        stdinEnabled:true
        stdout:SplitParser { onRead: data=>radio.receive(data) }
        onExited: if (radio.busy) radio.finish("Failed")
    }
}
