pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris

Singleton {
    id: hub
    readonly property string home: Quickshell.env("HOME")
    readonly property bool lab: Quickshell.env("XIUH_LAB") === "1"
    readonly property string config: (Quickshell.env("XDG_CONFIG_HOME") || home+"/.config")+"/xiuhcoatl"
    readonly property string cli: home+"/.local/bin/xiuhcoatl"
    readonly property string walls: home+"/.local/share/dvg-os/fondos"
    readonly property string defaultWall: walls+"/dvg-taberna.png"
    readonly property var locale: Qt.locale("es_MX")
    readonly property color gold: "#ffd881"
    readonly property color pale: "#fff3de"
    readonly property color muted: "#c7b2a6"
    readonly property color red: "#ee2347"
    readonly property color line: "#4ffff0ab"
    readonly property color soft: "#1affddac"
    readonly property color ink: "#170e11"
    readonly property color paper: "#0f090e"
    readonly property string tech: typeface.name || "Fira Sans"
    readonly property date now: clock.date
    readonly property var activeScreen: Hyprland.focusedMonitor
    readonly property string mainScreen: Quickshell.screens.find(s=>s.name.startsWith("eDP"))?.name
                                         || activeScreen?.name || Quickshell.screens[0]?.name || ""
    readonly property var options: prefs
    property string page: ""
    property string sheetScreen: ""
    property string previousPage: ""
    property string osdIcon: ""
    property int osdValue: 0
    property int backlight: -1
    property bool isRecording: false
    readonly property var sink: lab ? null : Pipewire.defaultAudioSink
    readonly property var mic: lab ? null : Pipewire.defaultAudioSource
    readonly property int volume: Math.round((sink?.audio?.volume ?? 0)*100)
    readonly property var battery: lab ? null : UPower.displayDevice
    readonly property bool hasBattery: !!battery?.isPresent
    readonly property bool charging:battery?.state===UPowerDeviceState.Charging
    readonly property int charge: Math.min(100,Math.max(0,Math.round((battery?.percentage ?? 0)*100)))
    readonly property var blue: lab ? null : Bluetooth.defaultAdapter
    readonly property var devices: lab ? [] : Networking.devices.values
    readonly property var connected: {
        for (const dev of devices) {
            if (!dev.connected) continue
            const net = dev.networks.values.find(n=>n.connected)
            if (net) return net
        }
        return null
    }
    readonly property bool online: devices.some(d=>d.connected)
    readonly property bool wifi: connected instanceof WifiNetwork
    readonly property bool ethernet: online && !wifi
    readonly property string networkName: connected?.name || (online ? "Red cableada" : "Sin conexión")
    readonly property var players: Mpris.players.values
    readonly property var player: players.find(p=>p.isPlaying) || players[0] || null
    readonly property var notices: server.trackedNotifications.values
    property var popup: null
    property bool hasWeather:false
    property var weather:null
    readonly property string weatherText:options.weather && weather && weather.c!==undefined ? Number(weather.c).toFixed(1)+" °C" : ""
    readonly property string weatherTime:weather?.time || ""
    readonly property string weatherIcon:!weather?"sun":weather.code>1?"cloud":weather.day?"sun":"moon"
    readonly property string weatherSummary:{
        const n=weather?.code || 0
        if (n<=1) return "Despejado"
        if (n===2) return "Parcialmente nublado"
        if (n===3) return "Nublado"
        if (n<50) return "Niebla"
        if (n<60) return "Llovizna"
        if (n<70) return "Lluvia"
        if (n<80) return "Nieve"
        if (n<90) return "Chubascos"
        return "Tormenta"
    }
    FileView {
        path:hub.config+"/zona.json";printErrors:false
        onLoaded:hub.hasWeather=true
    }
    Process {
        id:forecast
        command:[hub.cli,"weather"]
        stdout:StdioCollector {
            onStreamFinished:{
                try{hub.weather=JSON.parse(text.trim())}catch(e){hub.weather=null}
            }
        }
    }
    Timer {
        running:hub.hasWeather && prefs.weather && !hub.lab
        interval:900000;repeat:true;triggeredOnStart:true
        onTriggered:forecast.running=true
    }
    FontLoader { id: typeface; source: "dvg_orbitron.ttf" }
    SystemClock { id: clock; precision: prefs.seconds ? SystemClock.Seconds : SystemClock.Minutes }
    FileView {
        id: store
        atomicWrites: true
        path: hub.config+"/preferencias.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        adapter: JsonAdapter {
            id: prefs
            property string wallpaper: ""
            property string clockStyle: "heraldico"
            property bool seconds: true
            property bool autohide: false
            property bool awake: false
            property bool dnd: false
            property bool dock: true
            property bool workspaces: true
            property bool weather: true
        }
    }
    PwObjectTracker { objects: [hub.sink,hub.mic].filter(o=>o!==null) }
    Process {
        id: light
        command: [hub.cli,"brightness","read"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) hub.backlight=Number(text.trim()) }
    }
    Process {
        id: record
        command: [hub.cli,"recording"]
        stdout: StdioCollector { onStreamFinished: hub.isRecording=text.trim()==="true" }
    }
    Component.onCompleted: {
        light.running=true
        record.running=true
    }
    function cap(s) { return s.length ? s.charAt(0).toUpperCase()+s.slice(1) : "" }
    function fmt(pattern) { return locale.toString(now,pattern) }
    function run(args) { Quickshell.execDetached([cli].concat(args)) }
    function launch(args) { close(); Quickshell.execDetached(args) }
    function act(args) { close(); run(args) }
    function close() { page=""; previousPage=""; sheetScreen="" }
    function toggle(name, screenName) {
        const where=screenName || activeScreen?.name || mainScreen
        if (name===page && sheetScreen===where) { close(); return }
        popup=null
        sheetScreen=where
        previousPage=""
        page=name
        if (name==="system" || name==="volume") light.running=true
    }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            if(hub.page && !Quickshell.screens.some(s=>s.name===hub.sheetScreen))hub.close()
        }
    }
    function sub(name) {
        if (page===name) return
        previousPage=page
        page=name
    }
    function back() {
        if (!previousPage) {close();return}
        page=previousPage
        previousPage=""
    }
    function option(key) {
        if (key==="dnd") { prefs.dnd=!prefs.dnd; if(prefs.dnd)popup=null }
        if (key==="awake") prefs.awake=!prefs.awake
        if (key==="autohide") prefs.autohide=!prefs.autohide
    }
    function showMeter(icon, value) {
        if (icon==="brightness") backlight=value
        if (page) return
        osdIcon=icon; osdValue=value
        meterTimer.restart()
    }
    function useNotice(n) {
        if (!n) return
        const button=n.actions.find(a=>a.identifier==="default")
        if (button) { popup=null; close(); button.invoke() }
        else toggle("notifications")
    }
    function forget(n) { if(n===popup)popup=null; if(n)n.dismiss() }
    function zap() { popup=null; notices.slice().forEach(n=>n.dismiss()) }
    Timer { id:meterTimer; interval:1350; onTriggered:hub.osdIcon="" }
    Timer { id:toastTimer; interval:4900; onTriggered:hub.popup=null }
    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: true
        persistenceSupported: true
        onNotification: n=>{
            n.tracked=true
            if (n.lastGeneration) return
            if (!prefs.dnd && hub.page!=="notifications") {
                hub.popup=n
                toastTimer.interval=n.expireTimeout>0 ? Math.min(n.expireTimeout,8500) : 5100
                toastTimer.restart()
            }
            if (n.transient || n.expireTimeout>0) {
                expiry.createObject(n,{notice:n,interval:n.expireTimeout>0?n.expireTimeout:6000})
            }
            const past=hub.notices.slice()
            while(past.length>80) past.shift().expire()
        }
    }
    Component {
        id:expiry
        Timer {
            required property var notice
            running: true
            onTriggered: {
                if (hub.popup===notice) hub.popup=null
                if (notice?.tracked) notice.expire()
            }
        }
    }
    IpcHandler {
        target: "xiuh"
        function estado(): string {return "panel listo · "+(hub.page || "escritorio")}
        function toggle(name:string): void {hub.toggle(name)}
        function close(): void {hub.close()}
        function option(key:string): void {hub.option(key)}
        function osd(kind:string, value:int): void {hub.showMeter(kind,value)}
        function recording(active:bool): void {hub.isRecording=active}
    }
}
