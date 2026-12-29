// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Quickshell
import Quickshell.Bluetooth

ShellRoot {
    id:test
    RadioModel {id:radio;adapter:mock}
    RadioFixture {id:mock;radio:radio}
    function check(value,label) {
        if (!value) throw new Error("Error de Bluetooth · "+label)
    }
    function run() {
        check(!radio.opened && !radio.devices.length && !mock.scans,"sin actividad al arrancar")
        radio.opened=true
        check(radio.connected.length===2 && radio.saved.length===2 && radio.nearby.length===2,"categorías")
        check(radio.featured===mock.headphones && radio.level(radio.featured)===84,"batería principal")
        mock.headphones.batteryAvailable=false
        check(radio.level(mock.headphones)===-1 && radio.featured===mock.mouse,"sin telemetría")
        mock.mouse.battery=0
        check(radio.level(mock.mouse)===0,"cero por ciento")
        mock.phone.name="Teléfono\n<b>Texto</b>\u202e"
        check(!radio.name(mock.phone).includes("\n") && !radio.name(mock.phone).includes("\u202e"),"alias")
        radio.scan()
        radio.scan()
        check(mock.scans===1 && radio.scanning,"búsqueda única")
        radio.opened=false
        check(!radio.scanning && mock.stops===1,"cerrar detiene nuestra búsqueda")
        mock.discovering=true
        radio.opened=true
        radio.opened=false
        check(mock.discovering && mock.stops===1,"respetar búsqueda externa")
        radio.opened=true
        radio.discover()
        check(radio.pairingPage && radio.sorted.length===2 && radio.scanning,"ver solo cercanos")
        radio.choose(mock.phone)
        check(radio.confirmation==="pair" && !radio.busy && !mock.phone.paired,"confirmar antes de vincular")
        radio.approve()
        check(mock.stops===2 && !radio.scanning && radio.prompt?.code==="036751","comparar código")
        radio.cancel()
        check(!mock.approvals && !radio.prompt && !radio.busy,"cancelar sin aceptar")
        radio.choose(mock.phone)
        radio.approve()
        radio.answer("")
        check(mock.approvals===1 && mock.phone.paired && !radio.modal,"vincular")
        check(!radio.pairingPage && radio.managed===mock.phone && !mock.phone.trusted,"sin confianza automática")
        radio.ask("rename",mock.phone)
        radio.approve("Teléfono azul")
        check(mock.phone.name==="Teléfono azul","alias local")
        radio.ask("trust",mock.phone)
        radio.cancel()
        check(!mock.phone.trusted,"cancelar autorización")
        radio.ask("trust",mock.phone)
        radio.approve()
        check(mock.phone.trusted,"autorizar reconexión")
        radio.ask("untrust",mock.phone)
        radio.approve()
        check(!mock.phone.trusted,"revocar autorización")
        radio.choose(mock.phone)
        check(mock.phone.connected,"conectar")
        radio.choose(mock.phone)
        check(radio.confirmation==="disconnect" && mock.phone.connected,"confirmar desconexión")
        radio.approve()
        check(!mock.phone.connected && mock.phone.paired,"desconectar")
        radio.ask("forget",mock.phone)
        radio.cancel()
        check(mock.phone.paired,"cancelar olvido")
        radio.ask("forget",mock.phone)
        radio.approve()
        check(!mock.phone.paired && !radio.modal,"olvidar")
        mock.fail=true
        radio.choose(mock.keyboard)
        check(!radio.busy && radio.failure && !mock.keyboard.connected,"fallo recuperable")
        mock.fail=false
        mock.keyboard.blocked=true
        radio.choose(mock.keyboard)
        check(!mock.keyboard.connected && radio.failure,"equipo bloqueado")
        radio.manage(mock.keyboard)
        radio.ask("unblock",mock.keyboard)
        radio.approve()
        check(!mock.keyboard.blocked,"desbloquear con permiso")
        radio.discover()
        check(radio.scanning && !radio.managed,"separar gestión y emparejamiento")
        mock.requestKind="RequestPinCode"
        radio.choose(mock.gamepad)
        radio.approve()
        check(radio.prompt?.kind==="RequestPinCode","solicitar PIN")
        radio.opened=false
        check(!radio.modal && !radio.prompt && !mock.gamepad.paired,"cancelar al salir")
        radio.opened=true
        radio.choose(mock.gamepad)
        mock.devices.values=[mock.headphones,mock.keyboard]
        check(!radio.modal && !mock.gamepad.paired,"equipo fuera de alcance")
        radio.power()
        check(radio.confirmation==="off" && mock.enabled,"proteger equipos conectados")
        radio.approve()
        check(!mock.enabled && !radio.devices.length,"apagado")
        mock.state=BluetoothAdapterState.Blocked
        radio.power()
        check(!mock.enabled,"bloqueo de radio")
        mock.state=BluetoothAdapterState.Disabled
        radio.power()
        check(mock.enabled,"encendido")
        radio.adapter=null
        radio.scan()
        radio.power()
        check(!radio.busy && !radio.scanning && !radio.powered,"retirar adaptador")
        console.log("XIUH_BLUETOOTH_OK")
    }
    Timer {
        running:true;interval:100
        onTriggered:{
            try { test.run() }
            catch(error) {console.error(error)}
            Qt.quit()
        }
    }
}
