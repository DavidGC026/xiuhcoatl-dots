// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Quickshell.Io
import Quickshell.Networking

// Vive solo mientras está abierta la hoja de conexiones.
Item {
    id: net
    visible: false
    property var service: Hub.lab ? null : Networking
    readonly property bool available: service?.backend === NetworkBackendType.NetworkManager
    readonly property var devices: available ? service.devices.values : []
    function pick(type) {
        const adapters = devices.filter(d => d.type === type && d.nmManaged)
        return adapters.find(d => d.connected) || (type === DeviceType.Wired && adapters.find(d => d.hasLink)) || adapters[0] || null
    }
    readonly property var radio: pick(DeviceType.Wifi)
    readonly property var cable: pick(DeviceType.Wired)
    readonly property bool powered: !!service?.wifiEnabled
    readonly property bool hardware: !!service?.wifiHardwareEnabled
    readonly property bool hotspot: !!radio && radio.mode === WifiDeviceMode.AccessPoint
    readonly property bool canScan: !!radio && powered && hardware && !hotspot
    readonly property var detected: canScan ? radio.networks.values : []
    readonly property var currentWifi: detected.find(n => n.connected) || null
    property int tab: -1
    readonly property bool wireless: tab < 0 ? (!cable || (!!radio && (!cable.connected || !!currentWifi))) : tab === 0
    readonly property var adapter: wireless ? radio : cable
    readonly property var current: wireless ? currentWifi : cable?.network?.connected ? cable.network : null
    readonly property bool linked: !!current
    readonly property bool changing: adapter?.state === ConnectionState.Connecting || adapter?.state === ConnectionState.Disconnecting
    readonly property int strength: wireless && current ? percent(current) : 0
    readonly property int connectivity: service?.connectivity ?? NetworkConnectivity.Unknown
    readonly property bool limited: connectivity === NetworkConnectivity.Portal ||
                                    connectivity === NetworkConnectivity.Limited || connectivity === NetworkConnectivity.None
    readonly property string status: {
        if (!available) return "Servicio no disponible"
        if (!adapter) return "Sin adaptador"
        if (changing) return adapter.state === ConnectionState.Connecting ? "Conectando…" : "Desconectando…"
        if (wireless && !hardware) return "Bloqueado por el equipo"
        if (wireless && !powered) return "Wi-Fi apagado"
        if (wireless && hotspot) return "Punto de acceso"
        if (!wireless && !cable.hasLink) return "Cable desconectado"
        if (!linked) return "Sin conexión"
        switch (connectivity) {
        case NetworkConnectivity.Portal: return "Inicia sesión en la red"
        case NetworkConnectivity.Limited: return "Acceso limitado"
        case NetworkConnectivity.None: return "Sin internet"
        case NetworkConnectivity.Full: return "Con acceso a internet"
        default: return "Conectado"
        }
    }
    function percent(n) { return Math.max(0,Math.min(100,Math.round((n.signalStrength || 0)*100))) }
    function security(n) {
        switch (n?.security) {
        case WifiSecurityType.Open: return "Abierta"
        case WifiSecurityType.Owe: return "OWE"
        case WifiSecurityType.Sae: return "WPA3"
        case WifiSecurityType.Wpa2Psk: return "WPA2"
        case WifiSecurityType.WpaPsk: return "WPA"
        case WifiSecurityType.WpaEap: return "WPA empresarial"
        case WifiSecurityType.Wpa2Eap: return "WPA2 empresarial"
        case WifiSecurityType.Wpa3SuiteB192: return "WPA3 empresarial"
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep: return "WEP"
        default: return "Otra seguridad"
        }
    }
    function personal(n) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(n?.security)
    }
    function label(n) {
        return security(n) + (n?.known ? "  ·  Guardada" : "")
    }

    // Toma una instantánea del orden. Las variaciones de señal actualizan los
    // indicadores sin desplazar la fila que está bajo el puntero.
    property var nearby: []
    readonly property var candidates: detected.filter(n => n.name && !n.connected)
    function rebuild(reorder) {
        const entries = new Map()
        for (const n of candidates) {
            const key = n.security + "/" + n.name
            const prev = entries.get(key)
            if (!prev || (n.known && !prev.known) ||
                    (n.known === prev.known && n.signalStrength > prev.signalStrength))
                entries.set(key, n)
        }
        const order = new Map()
        if (!reorder) nearby.forEach((n,i) => order.set(n,i))
        const next = Array.from(entries.values()).sort((a,b) =>
            Number(b.known) - Number(a.known) || (order.get(a) ?? 9999) - (order.get(b) ?? 9999) ||
            b.signalStrength - a.signalStrength || a.name.localeCompare(b.name))
        if (next.length !== nearby.length || next.some((n,i) => n !== nearby[i])) nearby = next
        if (nearby.length) initialScan.stop()
    }
    onCandidatesChanged: arrange.restart()
    onDetectedChanged: {
        if (wireless && target && !busy && !detected.includes(target)) {
            reset()
            warn("La red ya no está disponible.")
        }
    }
    Timer { id: arrange; interval: 150; onTriggered: net.rebuild() }

    property var scanningDevice: null
    readonly property var wantedScanner: wireless && canScan ? radio : null
    function scanDevice(device) {
        if (scanningDevice && scanningDevice !== device) scanningDevice.scannerEnabled = false
        scanningDevice = device
        if (device) {
            device.scannerEnabled = true
            if (!candidates.length) initialScan.restart()
        } else {
            initialScan.stop()
            settle.stop()
        }
    }
    onWantedScannerChanged: scanDevice(wantedScanner)
    Component.onCompleted: { scanDevice(wantedScanner); rebuild(); lookup.restart() }
    Component.onDestruction: scanDevice(null)
    Timer { id: initialScan; interval: 8500 }
    readonly property bool refreshing: initialScan.running || rescan.running || settle.running
    function refresh() {
        if (!wantedScanner || refreshing || busy) return
        message = ""
        settle.restart()
        if (!Hub.lab) {
            rescan.command = ["nmcli","-w","5","device","wifi","rescan","ifname",radio.name]
            rescan.running = true
        }
    }
    Process {
        id: rescan
        onExited: code => {
            if (code && net.wantedScanner) net.warn("Espera unos segundos antes de buscar otra vez.")
        }
    }
    Timer { id: settle; interval: 2600; onTriggered: net.rebuild(true) }

    // Solo se consulta la interfaz. Ni el nombre de la red ni la clave
    // se pasan como argumento a un proceso.
    property string ip: ""
    property string band: ""
    readonly property string addressDevice: linked ? adapter?.name || "" : ""
    Timer {
        id: lookup; interval: 220
        onTriggered: {
            if (Hub.lab || !net.addressDevice) return
            if (address.running || frequency.running) { restart(); return }
            address.device = net.addressDevice
            address.command = ["nmcli","-w","4","-g","IP4.ADDRESS","device","show",address.device]
            address.running = true
            if (net.wireless) {
                frequency.device = net.addressDevice
                frequency.command = ["nmcli","-w","4","-g","IN-USE,FREQ","device","wifi","list",
                                     "ifname",frequency.device,"--rescan","no"]
                frequency.running = true
            }
        }
    }
    Process {
        id: address
        property string device: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (address.device === net.addressDevice) net.ip = text.split("/")[0].trim()
            }
        }
    }

    Process {
        id: frequency
        property string device: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (frequency.device !== net.addressDevice) return
                const active = /^\*:(\d+)/m.exec(text)
                if (!active) return
                const mhz = Number(active[1])
                net.band = mhz >= 5925 && mhz < 7125 ? "6 GHz" : mhz >= 4900 && mhz < 5925 ? "5 GHz" :
                           mhz >= 2400 && mhz < 2500 ? "2.4 GHz" : mhz+" MHz"
            }
        }
    }

    property string pane: ""
    property var target: null
    property string operation: ""
    readonly property bool busy: operation !== ""
    property string message: ""
    property bool failure: false
    signal clearKey()
    function warn(text) { failure = true; message = text }
    function reset() {
        deadline.stop()
        operation = ""
        pane = ""
        target = null
        clearKey()
        message = ""
        failure = false
    }
    function finished(text) { reset(); message = text }
    function selectTab(index) {
        if (busy) return
        reset()
        tab = index
    }
    function choose(network) {
        if (!network || busy || changing) return
        reset()
        tab = wireless ? 0 : 1
        target = network
        if (network.connected) pane = "disconnect"
        else if (!wireless || network.known || network.security === WifiSecurityType.Open) pane = "join"
        else pane = personal(network) ? "key" : "advanced"
    }
    function turnRadio() {
        if (!radio || !hardware || busy || changing || hotspot) return
        reset()
        tab = 0
        if (powered) pane = "off"
        else power(true)
    }
    function power(value) {
        if (!radio || !hardware || busy || hotspot) return
        start(value ? "on" : "off")
        service.wifiEnabled = value
    }
    function start(action) {
        message = ""
        failure = false
        operation = action
        deadline.restart()
    }
    function submit(field) {
        if (busy || changing) return
        if (pane === "off") { power(false); return }
        if (!target || !adapter || (wireless ? !detected.includes(target) : target !== cable.network)) {
            reset(); warn("La red ya no está disponible."); return
        }
        if (pane === "disconnect" && target.connected) {
            start("disconnect")
            target.disconnect()
        } else if (pane === "forget" && !target.connected && target.known) {
            start("forget")
            target.forget()
        } else if (pane === "key" && !target.connected && personal(target)) {
            if (!field.text.length) { warn("Escribe la contraseña."); return }
            start("join")
            try { target.connectWithPsk(field.text) } finally { clearKey() }
        } else if (pane === "join" && !target.connected) {
            start("join")
            target.connect()
        } else reset()
    }
    function checkResult() {
        if (operation === "on" && powered) finished("Wi-Fi encendido.")
        else if (operation === "off" && !powered) reset()
        else if (operation === "disconnect" && !target?.connected) finished("Red desconectada.")
        else if (operation === "forget" && !target?.known) { finished("Red olvidada."); rebuild(true) }
        else if (operation === "join" && target?.connected) finished("Conexión establecida.")
        else if (pane && pane !== "off" && !target) {
            reset(); warn("La red salió del alcance.")
        }
    }
    onPoweredChanged: Qt.callLater(checkResult)
    onCurrentChanged: { ip = ""; band = ""; lookup.restart() }
    onTargetChanged: Qt.callLater(checkResult)
    Connections {
        target: net.target
        function onConnectedChanged() { Qt.callLater(net.checkResult) }
        function onKnownChanged() { Qt.callLater(net.checkResult) }
        function onConnectionFailed(reason) {
            if (net.operation !== "join") return
            deadline.stop()
            net.operation = ""
            if (reason === ConnectionFailReason.NoSecrets && net.personal(net.target)) {
                net.pane = "key"
                net.warn("Revisa la contraseña e inténtalo de nuevo.")
            } else if (reason === ConnectionFailReason.WifiNetworkLost) {
                net.reset(); net.warn("Se perdió la señal de la red.")
            } else {
                if (!net.personal(net.target) && net.wireless && reason === ConnectionFailReason.NoSecrets)
                    net.pane = "advanced"
                net.warn("No se pudo conectar. Revisa la red y sus ajustes.")
            }
        }
    }
    Timer {
        id: deadline; interval: net.operation === "join" ? 40000 : 10000
        onTriggered: {
            net.checkResult()
            if (net.busy) { net.reset(); net.warn("La operación tardó demasiado. Revisa la conexión.") }
        }
    }
    Timer {
        running: !!net.message && !net.pane
        interval: 5500
        onTriggered: net.message = ""
    }
}
