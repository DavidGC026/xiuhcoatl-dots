// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

// The panel owns MPRIS. Only ephemeral display data and output peak values
// travel to the native desktop. No track information goes into preferences.
Scope {
    id: music
    required property var controller
    property var preferred:null
    readonly property var players: {
        const list=Mpris.players.values.filter(p=>p && !/\.playerctld$/.test(p.dbusName))
        // WebKit can export a second session for the very same native player.
        // Keep separate tabs and unrelated players selectable.
        return list.filter(p=>!isWeb(p) || !list.some(q=>q!==p && !isWeb(q)
            && p.identity===q.identity && p.trackTitle===q.trackTitle
            && (!p.trackArtist || !q.trackArtist || p.trackArtist===q.trackArtist)))
    }
    function isWeb(p) { return (p.dbusName || "").includes(".org.webkit.") }
    function ranked(items) {
        return items.find(p=>p.trackArtUrl && p.trackTitle) || items.find(p=>p.trackTitle) || items[0]
    }
    readonly property var player: {
        if(preferred && players.includes(preferred)) return preferred
        return ranked(players.filter(p=>p.isPlaying)) ||
               ranked(players.filter(p=>p.playbackState===MprisPlaybackState.Paused)) ||
               ranked(players) || null
    }
    onPlayersChanged:if(preferred && !players.includes(preferred))preferred=null
    readonly property bool available:!!player && (player.isPlaying ||
        (player.playbackState===MprisPlaybackState.Paused && !!(player.trackTitle || player.trackArtist)))
    // Recording can coexist with the player. Notification privacy remains
    // independent, and only explicitly opted-in profiles expose track data.
    readonly property bool privacy:controller.isRecording &&
        !(controller.options.orbMusic && controller.options.musicInRecordings)
    readonly property bool showTrack:available && controller.options.orbMusic && !privacy &&
        (controller.isRecording || !controller.orbState)
    readonly property bool canCount:!!player?.positionSupported && !!player?.lengthSupported && player.length>0
    readonly property bool canSeek:canCount && !!player?.canSeek
    readonly property string trackKey:player ? player.dbusName+"#"+player.uniqueId : ""
    readonly property string cover: {
        const url=player?.trackArtUrl?.toString() || ""
        return /^file:\/\/\/(?!\/)/.test(url) && url.length<4096 ? url : ""
    }
    function seconds() {
        return canCount ? Math.max(0,Math.min(player.length,player.position || 0)) : 0
    }
    function timeText(value) {
        const n=Math.max(0,Math.floor(value || 0))
        const pad=k=>String(k).padStart(2,"0")
        return (n>=3600 ? Math.floor(n/3600)+":"+pad(Math.floor(n/60)%60) : Math.floor(n/60))+":"+pad(n%60)
    }
    function seek(fraction,key) {
        if(key===trackKey && canSeek && Number.isFinite(fraction) && fraction>=0 && fraction<=1)
            player.position=Math.max(0,Math.min(fraction*player.length,player.length-.05))
    }
    readonly property string description:JSON.stringify(!showTrack ? {enabled:controller.options.orbMusic && !privacy} : {
        enabled:true, key:trackKey, playing:player.isPlaying,
        capture:controller.isRecording?controller.orbState:"",
        title:(player.trackTitle || player.identity || "Música").slice(0,240),
        artist:(player.trackArtist || player.trackAlbum || player.identity || "").slice(0,200),
        art:cover, canToggle:player.canTogglePlaying, previous:player.canGoPrevious, next:player.canGoNext,
        duration:canCount?player.length:0, seek:canSeek
    })
    function execute(request) {
        if(request.action==="panel") {
            controller.toggle("music",controller.mainScreen)
            return
        }
        if(!showTrack || request.key!==trackKey) return
        switch(request.action) {
        case "toggle": if(player.canTogglePlaying)player.togglePlaying(); break
        case "next": if(player.canGoNext)player.next(); break
        case "previous": if(player.canGoPrevious)player.previous(); break
        case "seek": seek(request.fraction,request.key); break
        }
    }
    // Share one meter across all visible Home surfaces. A vanished client must
    // release its subscription even if the QML socket lives until the next GC.
    property var subscribers:[]
    readonly property bool ticking:subscribers.length>0 && showTrack && !!player?.isPlaying
    readonly property bool reactive:ticking && controller.options.musicPulse &&
        subscribers.some(peer=>peer && peer.connected && peer.motion)
    function drop(peer) {
        if(subscribers.includes(peer))
            subscribers=subscribers.filter(c=>c && c!==peer)
    }
    function watch(peer,msg) {
        peer.motion=msg.motion===true
        if(msg.visible!==true) {
            drop(peer)
            return
        }
        if(!subscribers.includes(peer))subscribers=subscribers.concat([peer])
        peer.send(description)
        if(showTrack && canCount)peer.send(JSON.stringify({position:seconds()}))
        if(peer.motion && peaks.running && peaks.previous>=0)peer.send('{"peak":'+peaks.previous+'}')
    }
    function broadcast(data,onlyMotion=false) {
        for(const c of subscribers)
            if(c && c.connected && (!onlyMotion || c.motion))c.send(data)
    }
    function sample() {
        if(subscribers.length && showTrack && canCount)
            broadcast(JSON.stringify({position:seconds()}))
    }
    function publish() {
        broadcast(description)
        sample()
    }
    onDescriptionChanged:Qt.callLater(publish)
    Connections {
        target:music.player
        function onPositionChanged() { Qt.callLater(music.sample) }
    }
    Timer {
        running:music.ticking && music.canCount
        interval:750;repeat:true
        onTriggered:music.sample()
    }
    // This monitor reports a scalar peak. Never select the audio input.
    PwNodePeakMonitor {
        id:meter
        node:music.reactive?Pipewire.defaultAudioSink:null
        enabled:!!node && music.reactive
    }
    Timer {
        id:peaks
        property int previous:-1
        interval:52;repeat:true;running:music.reactive && !!meter.node
        onRunningChanged: {
            previous=-1
            if(!running)music.broadcast('{"peak":0}',true)
        }
        onTriggered:{
            const n=Math.max(0,Math.min(100,Math.round((meter.peak || 0)*100)))
            if(n!==previous) {
                previous=n
                music.broadcast('{"peak":'+n+'}',true)
            }
        }
    }
    SocketServer {
        path:music.controller.runtime+"/music"
        active:true
        handler:Socket {
            id:client
            property bool motion:false
            onConnectionStateChanged:if(!connected)music.drop(client)
            onError:music.drop(client)
            function send(s) {
                if(!connected)return
                write(s+"\n")
                flush()
            }
            parser:SplitParser {
                onRead:data=>{
                    if(data.length>2048)return
                    let msg
                    try {msg=JSON.parse(data)} catch(e) {return}
                    if(!msg)return
                    if(msg.action==="watch")music.watch(client,msg)
                    else if(music.subscribers.includes(client))music.execute(msg)
                }
            }
        }
    }
}
