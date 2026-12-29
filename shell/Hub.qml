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

Singleton {
    id: hub
    readonly property string home: Quickshell.env("HOME")
    readonly property bool lab: Quickshell.env("XIUH_LAB") === "1"
    readonly property string config: (Quickshell.env("XDG_CONFIG_HOME") || home+"/.config")+"/xiuhcoatl"
    readonly property string cli: home+"/.local/bin/xiuhcoatl"
    readonly property string walls: home+"/.local/share/dvg-os/fondos"
    readonly property string defaultWall: walls+"/dvg-taberna.png"
    readonly property var locale: Qt.locale("es_MX")
    readonly property int theme: Math.max(0,Math.min(4,prefs.theme))
    readonly property real alpha: Math.max(.66,Math.min(1,prefs.opacity/100))
    readonly property var palette: ["#ffd881","#ffb175","#88dcff","#7ce8bd","#d5b1ff"]
    readonly property var highlights: ["#ee2347","#f56832","#408eff","#19a97e","#a05deb"]
    readonly property var paletteNames: ["DVG","Ámbar","Azul","Jade","Amatista"]
    readonly property color gold: palette[theme]
    readonly property color pale: "#fff3de"
    readonly property color muted: "#c7b2a6"
    readonly property color red: highlights[theme]
    readonly property color line: Qt.alpha(gold,.32)
    readonly property color soft: Qt.alpha(gold,.105)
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
    property var trail:[]
    readonly property string previousPage:trail.length?trail[trail.length-1]:""
    // Only a new profile queues the tour. Wait for the monitor layout to settle.
    FileView {
        id: receipt
        path: hub.home+"/.local/state/xiuhcoatl/bienvenida"
        printErrors: false
        atomicWrites: true
        onLoaded: if (text().trim()==="pendiente") firstVisit.start()
    }
    Timer {
        id: firstVisit
        interval: 1200
        onTriggered: {
            if (hub.page || hub.isRecording || !hub.mainScreen) return
            hub.toggle("welcome")
        }
    }
    function welcomeShown() {
        firstVisit.stop()
        if (receipt.text().trim()==="pendiente") receipt.setText("vista\n")
    }
    property string shareToken:""
    property var report:({})
    readonly property bool checking:updates.busy
    readonly property int updateCount:report.updates?.length || 0
    function check(action) { updates.send(["updates",action]) }
    Request {
        id:updates
        onDone: result=>{ hub.report=result }
    }
    Timer {
        running:prefs.autoUpdates && !hub.lab && hub.online
        interval:6*3600000; repeat:true
        onTriggered:hub.check("auto")
    }
    Timer {
        running:prefs.autoUpdates && !hub.lab && hub.online
        interval:45000
        onTriggered:hub.check("auto")
    }
    property string osdIcon: ""
    property int osdValue: 0
    property int backlight: -1
    property var capture:({})
    property double syncAt:0
    readonly property bool isRecording:!!capture.phase
    readonly property bool paused:capture.phase==="paused"
    readonly property bool quiet:prefs.dnd || isRecording && prefs.privacy
    readonly property bool canPause:["recording","paused"].includes(capture.phase)
    readonly property string elapsed:{
        const now=hub.now.getTime()
        const s=Math.max(0,Math.floor((capture.elapsed || 0)+(capture.phase==="recording"?(now-syncAt)/1000:0)))
        const two=n=>String(n).padStart(2,"0")
        return (s>=3600?two(Math.floor(s/3600))+":":"")+two(Math.floor(s/60)%60)+":"+two(s%60)
    }
    function captureState(obj) {
        syncAt=Date.now()
        capture=obj
    }
    onQuietChanged:if(quiet)popup=null
    function shareCapture(token) {
        shareToken=token
        sub("phone")
    }
    readonly property string runtime:(Quickshell.env("XDG_RUNTIME_DIR") || "")+"/xiuhcoatl/"+Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    property string assistant:""
    property var assistantNotice:null
    property bool transferred:false
    function activity(event) {
        if(event==="transfer") {
            transferred=true
            transferReset.restart()
        } else if(["listening","thinking","idle"].includes(event)) {
            assistant=event==="idle"?"":event
            assistantReset.restart()
        }
    }
    Timer {id:transferReset;interval:4700;onTriggered:hub.transferred=false}
    Timer {id:assistantReset;interval:120000;onTriggered:hub.assistant=""}
    readonly property string orbState:!prefs.orbSignals?"":isRecording?(paused?"paused":"recording"):
                                       assistant || (transferred?"transfer":"")
    FileView {id:orbFile;path:hub.runtime+"/orbita.json";atomicWrites:true;printErrors:false}
    readonly property string orbPayload:JSON.stringify({
        activity:orbState,theme:theme,alpha:alpha,swap:prefs.swapWidgets,flip:prefs.flipMeters,
        rest:prefs.orbRest,dock:prefs.dock?prefs.dockSize:0
    })
    function writeOrb() { orbFile.setText(orbPayload) }
    onOrbPayloadChanged:writeTimer.restart()
    Timer {id:writeTimer;interval:45;onTriggered:hub.writeOrb()}
    readonly property var sink: lab ? null : Pipewire.defaultAudioSink
    readonly property var mic: lab ? null : Pipewire.defaultAudioSource
    readonly property int volume: Math.round((sink?.audio?.volume ?? 0)*100)
    readonly property var battery: lab ? null : UPower.displayDevice
    readonly property bool hasBattery: !!battery?.isPresent
    readonly property bool charging:battery?.state===UPowerDeviceState.Charging
    readonly property bool onBattery:hasBattery && battery.state===UPowerDeviceState.Discharging
    readonly property int charge: Math.min(100,Math.max(0,Math.round((battery?.percentage ?? 0)*100)))
    property int warningLevel:0
    function batteryCheck() {
        if(!hasBattery || charging || charge>17 || !prefs.batteryAlerts) { warningLevel=0; return }
        if(battery?.state!==UPowerDeviceState.Discharging) return
        const level=charge<=5?2:charge<=15?1:0
        if(!level || level<=warningLevel) return
        warningLevel=level
        Quickshell.execDetached(["notify-send","-a","Xiuhcóatl","-u",level===2?"critical":"normal",
                                 level===2?"Batería crítica":"Batería baja",
                                 "Queda "+charge+" %. Conecta el cargador."])
    }
    Timer { id:warning;interval:1500;onTriggered:hub.batteryCheck() }
    onChargeChanged:warning.restart()
    onChargingChanged:warning.restart()
    onHasBatteryChanged:warning.restart()
    readonly property var blue: lab ? null : Bluetooth.defaultAdapter
    RadioModel { id:radioModel; adapter:hub.blue; opened:hub.page==="bluetooth" }
    readonly property var radio:radioModel
    readonly property int blueCount: blue?.enabled ? blue.devices.values.filter(d=>d?.connected).length : 0
    readonly property string blueStatus: !blue ? "Sin adaptador" : !blue.enabled ? "Apagado" :
        blueCount ? blueCount + (blueCount === 1 ? " conectado" : " conectados") :
        blue.discovering ? "Buscando…" : "Activo"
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
    MusicBridge { id:musicBridge; controller:hub }
    readonly property var music:musicBridge
    readonly property var players:musicBridge.players
    readonly property var player:musicBridge.player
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
    SystemClock { id: clock; precision: prefs.seconds || hub.isRecording ? SystemClock.Seconds : SystemClock.Minutes }
    // Merge a slider drag or a multi-property restore into one atomic write.
    Timer {id:persist;interval:105;onTriggered:store.writeAdapter()}
    FileView {
        id: store
        atomicWrites: true
        path: hub.config+"/preferencias.json"
        watchChanges: true
        onFileChanged: if (!persist.running) reload()
        onAdapterUpdated: persist.restart()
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
            property bool privacy:true
            property bool orbSignals:true
            property bool orbRest:true
            property bool orbMusic:true
            property bool musicPulse:true
            property bool musicInRecordings:false
            property bool batteryAlerts:true
            onBatteryAlertsChanged:warning.restart()
            property bool autoUpdates:true
            property int theme:0
            property int opacity:97
            property int dockSize:100
            property string clockCorner:"right"
            property bool swapWidgets:false
            property bool flipMeters:false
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
        command: [hub.cli,"record-status"]
        stdout: StdioCollector {
            onStreamFinished:{
                try {hub.captureState(JSON.parse(text))} catch(e){}
            }
        }
    }
    Component.onCompleted: {
        light.running=true
        record.running=true
        hub.check("cached")
        warning.restart()
        hub.writeOrb()
    }
    Timer {
        interval:5000;repeat:true;running:hub.isRecording
        onTriggered:record.running=true
    }
    function cap(s) { return s.length ? s.charAt(0).toUpperCase()+s.slice(1) : "" }
    function fmt(pattern) { return locale.toString(now,pattern) }
    function run(args) { Quickshell.execDetached([cli].concat(args)) }
    function launch(args) { close(); Quickshell.execDetached(args) }
    function act(args) { close(); run(args) }
    function close() { page=""; trail=[]; shareToken=""; sheetScreen="" }
    function toggle(name, screenName) {
        const where=screenName || activeScreen?.name || mainScreen
        if (name===page && sheetScreen===where) { close(); return }
        popup=null
        sheetScreen=where
        trail=[]
        shareToken=""
        page=name
        if (name==="system" || name==="volume") light.running=true
    }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            recoverLayout.restart()
            if(hub.page && !Quickshell.screens.some(s=>s.name===hub.sheetScreen))hub.close()
        }
    }
    Timer {
        id:recoverLayout;interval:800;running:true
        onTriggered:hub.run(["displays","restore"])
    }
    Connections {
        target:Hyprland
        function onRawEvent(event) {
            if (event.name==="configreloaded" || event.name==="monitoradded" || event.name==="monitorremoved")
                recoverLayout.restart()
        }
    }
    function sub(name) {
        if (page===name) return
        trail=trail.concat([page])
        page=name
    }
    function back() {
        if (!previousPage) {close();return}
        if(page==="phone")shareToken=""
        page=previousPage
        trail=trail.slice(0,-1)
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
    function handleActivity(n) {
        const app=n.appName || "",title=n.summary || ""
        // Handle only application status headers. Chat content and filenames
        // never enter the orb state file.
        if (/^tanatl$/i.test(app) && /^(transferencia|copia|envío|descarga|movimiento|transfer|copy) (completad[oa]|finalizad[oa]|terminad[oa]|complete|successful)\b/i.test(title))
            activity("transfer")
        if (/^(jarvis|waydroid[ .·-]+jarvis)$/i.test(app)) {
            if (/^(?:Jarvis está )?(escuchando|dictando|grabando|listening)\b/i.test(title)) {
                assistantNotice=n
                activity("listening")
            } else if (/^(?:Jarvis está )?(pensando|procesando|transcribiendo|thinking|processing)\b/i.test(title)){
                assistantNotice=n
                activity("thinking")
            }
            else if (/^(respuesta lista|listo|ha terminado|tarea terminada|turno terminado)\b/i.test(title))activity("idle")
        }
    }
    Connections {
        target:hub.assistantNotice
        function onSummaryChanged() {if(hub.assistantNotice)hub.handleActivity(hub.assistantNotice)}
        function onClosed(reason) {
            if(hub.assistant==="listening")hub.activity("idle")
            else if(hub.assistant==="thinking")responseReset.restart()
            hub.assistantNotice=null
        }
    }
    Timer {id:responseReset;interval:15000;onTriggered:if(!hub.assistantNotice && hub.assistant==="thinking")hub.activity("idle")}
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
            hub.handleActivity(n)
            if (!hub.quiet && hub.page!=="notifications") {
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
        function recording(active:bool): void {hub.captureState(active?{phase:"recording"}:{})}
        function capture(json:string): void {hub.captureState(JSON.parse(json))}
        function activity(event:string): void {hub.assistantNotice=null;responseReset.stop();hub.activity(event)}
        function indicators(): string {return JSON.stringify({orb:hub.orbState,quiet:hub.quiet,popup:!!hub.popup,phase:hub.capture.phase||"",elapsed:hub.elapsed})}
    }
}
