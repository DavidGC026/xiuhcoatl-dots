// SPDX-License-Identifier: GPL-3.0-or-later
// tests/sesion.sh copia este archivo y el modelo a un perfil con bus aislado.
import QtQuick
import Quickshell
import Quickshell.Networking

ShellRoot {
    id: test
    property int step: 0
    property string text: ""
    property bool reject: false
    property int attempts: 0

    component Access: QtObject {
        property string name: ""
        property real signalStrength: .70
        property int security: WifiSecurityType.Wpa2Psk
        property bool known: false
        property bool connected: false
        signal connectionFailed(int reason)
        function connect() {
            ++test.attempts
            if (test.reject) { connectionFailed(ConnectionFailReason.NoSecrets); return }
            if (this !== wire) for (const n of wifi.networks.values) n.connected = false
            connected = true
            known = true
        }
        function connectWithPsk(value) { if (value.length) connect() }
        function disconnect() { connected = false }
        function forget() { known = false }
    }
    Access { id: home; name: "Casa"; connected: true; known: true }
    Access { id: saved; name: "Teléfono"; signalStrength: .41; known: true }
    Access { id: openNet; name: "Café"; security: WifiSecurityType.Open }
    Access { id: point; name: "Red : < & >"; signalStrength: .95 }
    Access { id: weak; name: point.name; signalStrength: .14 }
    Access { id: office; name: "Empresa"; security: WifiSecurityType.Wpa2Eap }
    Access { id: wire; name: "Cable" }
    QtObject {
        id: wifi
        readonly property int type: DeviceType.Wifi
        readonly property bool nmManaged: true
        readonly property bool connected: networks.values.some(n => n.connected)
        readonly property string name: "prueba0"
        readonly property int mode: WifiDeviceMode.Station
        property bool scannerEnabled: false
        property var networks: ({values:[home, saved, openNet, point, weak, office]})
    }
    QtObject {
        id: ethernet
        readonly property int type: DeviceType.Wired
        readonly property bool nmManaged: true
        readonly property bool connected: wire.connected
        readonly property string name: "prueba1"
        property bool hasLink: false
        readonly property var network: hasLink ? wire : null
    }
    QtObject {
        id: fake
        readonly property int backend: NetworkBackendType.NetworkManager
        property bool wifiEnabled: true
        property bool wifiHardwareEnabled: true
        property int connectivity: NetworkConnectivity.Full
        property var devices: ({values:[wifi,ethernet]})
    }
    NetworkModel {
        id: model
        service: fake
        onClearKey: test.text = ""
    }
    function check(ok) { if (!ok) throw new Error("Falló el paso "+step) }
    function run() {
        switch (++step) {
        case 1:
            model.rebuild()
            check(model.available && model.linked && model.current === home && wifi.scannerEnabled)
            check(model.nearby.length === 4 && model.nearby[0] === saved && model.nearby[1] === point)
            model.choose(point)
            check(model.pane === "key" && attempts === 0)
            model.submit(test)
            check(attempts === 0 && model.failure)
            reject = true
            text = "x".repeat(10)
            model.submit(test)
            check(attempts === 1 && !text && model.failure && !model.busy && model.pane === "key")
            reject = false
            text = "x".repeat(10)
            model.submit(test)
            check(!text && model.current === point)
            break
        case 2:
            check(!model.busy && !model.pane && attempts === 2)
            model.choose(saved)
            check(model.pane === "join" && !saved.connected)
            model.submit(test)
            break
        case 3:
            check(saved.connected && !model.busy)
            model.choose(saved)
            check(model.pane === "disconnect" && saved.connected)
            model.reset()
            check(saved.connected)
            model.choose(saved)
            model.submit(test)
            break
        case 4:
            check(!saved.connected && !model.busy)
            model.choose(saved)
            model.pane = "forget"
            check(saved.known)
            model.submit(test)
            break
        case 5:
            check(!model.busy && !saved.known)
            model.choose(office)
            check(model.pane === "advanced")
            model.choose(openNet)
            check(model.pane === "join")
            model.submit(test)
            break
        case 6:
            check(!model.busy && openNet.connected)
            fake.connectivity = NetworkConnectivity.Portal
            check(model.limited && model.status.includes("sesión"))
            model.turnRadio()
            check(model.pane === "off" && fake.wifiEnabled)
            model.submit(test)
            break
        case 7:
            check(!model.busy && !fake.wifiEnabled && !wifi.scannerEnabled)
            model.turnRadio()
            break
        case 8:
            check(!model.busy && fake.wifiEnabled && wifi.scannerEnabled)
            model.selectTab(1)
            check(!wifi.scannerEnabled && !model.linked && model.status === "Cable desconectado")
            ethernet.hasLink = true
            model.choose(wire)
            model.submit(test)
            break
        case 9:
            check(!model.busy && model.linked && model.current === wire)
            model.selectTab(0)
            model.choose(weak)
            text = "x".repeat(10)
            wifi.networks = {values:[openNet]}
            check(!text && !model.pane && model.failure)
            fake.wifiHardwareEnabled = false
            check(!wifi.scannerEnabled && !model.canScan)
            fake.devices = {values:[]}
            check(!model.adapter)
            console.log("XIUH_RED_OK")
            Qt.quit()
        }
    }
    Timer {
        running: true; interval: 65; repeat: true
        onTriggered: {
            try { test.run() }
            catch (error) { stop(); console.error(error); Qt.quit() }
        }
    }
}
