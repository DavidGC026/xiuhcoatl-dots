import QtQuick
import Dvg.Orbita

Item {
    id: screen
    width:1920
    height:deck.preview?1200:600
    focus:deck.preview
    Keys.onEscapePressed:if(deck.preview)Qt.quit()
    Image {
        anchors.fill:parent
        visible:deck.preview
        source:visible?wallpaper:""
        fillMode:Image.PreserveAspectCrop
        asynchronous:false
        cache:false
    }
    Item {
        id: scene
        anchors.bottom:parent.bottom
        width:parent.width;height:parent.height*(deck.preview?.5:1)
        readonly property int theme:Math.min(4,Math.max(0,deck.appearance.theme ?? deck.tint))
        property color gold:["#ffd881","#ffb175","#88dcff","#7ce8bd","#d5b1ff"][theme]
        property color deep:["#e31334","#ff4412","#145bfd","#009792","#7d24fb"][theme]
        readonly property bool swap:!!deck.appearance.swap
        readonly property bool flip:!!deck.appearance.flip
        readonly property real lift:Math.max(0,(deck.appearance.dock ?? 100)-100)*.9*u
        readonly property bool slim:width<height*1.72
        readonly property real u:Math.min(width/(slim?1000:1655),height/600)
        readonly property real base:height-602*u
        readonly property real center:width/2
        readonly property real spread:Math.min(width*.133,286*u)
        // The bridge decides whether a track may be shown. The activity
        // file reaches Home later and must not replace it on record/pause.
        readonly property bool musical:!!playback.track.key && !slim
        MusicLink {
            id:playback
            watching:!deck.preview && desk.exposed && !scene.slim
            motion:watching && deck.moving && !sphere.low && !scene.modal
        }
        onMusicalChanged:updateMask.restart()
        property var contextItem:null
        property bool modal:contextItem!==null
        property string message:""
        property point cursor:Qt.point(0,0)
        function dismiss(){
            contextItem=null
            updateMask.restart()
        }
        function context(item,at){
            contextItem=item
            cursor=at
            updateMask.restart()
        }
        function toast(text){message=text;toastTimer.restart()}
        function inputRegions(){
            if(deck.preview)return
            if(modal){
                desk.regions([Qt.rect(0,0,width,height)])
                return
            }
            let rects=[]
            function includeItem(item){
                if(!item || !item.visible)return
                const r=item.mapToItem(scene,0,0,item.width,item.height)
                rects.push(Qt.rect(r.x-1,r.y-1,r.width+2,r.height+2))
            }
            for(let i=0;i<launchers.count;i++)includeItem(launchers.itemAt(i))
            includeItem(buttons)
            includeItem(sphere)
            includeItem(jarvis)
            includeItem(musicShortcut)
            includeItem(wave.dialRegion)
            includeItem(wave.controlsRegion)
            includeItem(ram)
            includeItem(disk)
            desk.regions(rects)
        }
        Component.onCompleted:updateMask.restart()
        onWidthChanged:updateMask.restart()
        onHeightChanged:updateMask.restart()
        Timer {id:updateMask;interval:15;onTriggered:scene.inputRegions()}
        Timer {id:toastTimer;interval:2250;onTriggered:scene.message=""}
        Connections {
            target:deck
            function onAppearanceChanged(){updateMask.restart()}
            function onHomeChanged(){scene.dismiss();updateMask.restart()}
            function onTargetChanged(){updateMask.restart()}
            function onNotice(message){scene.toast(message)}
        }
        Connections {target:desk;function onPreviewNotice(text){scene.toast(text)}}
        Rectangle {
            anchors.fill:parent
            gradient:Gradient{
                GradientStop {position:0;color:"#00080508"}
                GradientStop {position:.29;color:"#230a060b"}
                GradientStop {position:.66;color:"#500a060b"}
                GradientStop {position:1;color:"#6a050308"}
            }
        }
        Item {
            id:apps
            property real u:scene.u
            x:scene.swap?scene.center+(scene.slim?26*u:scene.spread):scene.center-(scene.slim?26*u:scene.spread)-width
            y:scene.base+90*u
            width:426*u;height:354*u
            Repeater {
                id:launchers
                model:deck.homeApps
                Tile {
                    id: tile
                    required property int index
                    required property var modelData
                    objectName:"homeApp"+index
                    owner:scene;app:modelData;gold:scene.gold
                    u:scene.u
                    x:index%3*142*u
                    y:Math.floor(index/3)*137*u
                    width:142*u;height:131*u
                    iconSize:84*u
                    desktop:true
                    current:false
                    fontSize:17*u
                    onClicked:deck.launch(app.key)
                    onMenu:p=>scene.context(app,p)
                    onFavor:deck.togglePin(app.key)
                }
            }
            Row {
                id:buttons
                property real u:scene.u
                spacing:14*u
                anchors.horizontalCenter:parent.horizontalCenter
                y:Math.min(2,Math.ceil(launchers.count/3))*137*u+16*u+(2-Math.ceil(launchers.count/3))*52*u
                Pill {
                    objectName:"allApps"
                    u:scene.u
                    width:226*u;height:54*u;size:18
                    glyph:"grid";filledIcon:true;text:"Aplicaciones"
                    gold:scene.gold;selected:true
                    onTriggered:desk.openDrawer(false)
                }
                Pill {
                    objectName:"editHome"
                    u:scene.u
                    height:54*u
                    glyph:"sliders";hint:"Personalizar"
                    gold:scene.gold
                    color:hovered?Qt.tint("#190f12",Qt.alpha(gold,.14)):"#e8170f12"
                    border.color:Qt.alpha(gold,.6)
                    onTriggered:desk.openDrawer(true)
                }
            }
        }
        Halo {
            visible:!scene.slim
            x:scene.center-width/2
            y:scene.base+10*scene.u-scene.lift
            width:555*scene.u;height:514*scene.u
            gold:scene.gold;deep:scene.deep
        }
        Orb {
            id:sphere
            objectName:"homeSphere"
            x:scene.center-width/2
            y:scene.base+79*u-scene.lift
            width:357*u;height:width
            visible:!scene.slim && !scene.musical
            u:scene.u;gold:scene.gold;deep:scene.deep
            running:visible && desk.exposed && !scene.modal
            fps:deck.meters.plugged?20:12
            onChangeDesign:desk.openDrawer(true)
        }
        Pill {
            id:jarvis
            u:scene.u;gold:scene.gold
            visible:!scene.slim && !scene.musical
            anchors.horizontalCenter:parent.horizontalCenter
            y:scene.base+448*u-scene.lift
            height:44*u;width:Math.max(146*u,implicitWidth+12*u)
            text:sphere.activityText || (sphere.title.length>19?sphere.title.slice(0,18)+"…":sphere.title)
            size:18
            glyph:sphere.activity==="recording"?"record":sphere.activity==="paused"?"pause":sphere.activity==="transfer"?"check":deck.target.key?"voice":"sliders"
            color:hovered?Qt.tint("#1a0a0e",Qt.alpha(gold,.14)):"#ed130b0d"
            border.color:Qt.alpha(gold,.63)
            onTriggered:sphere.open()
        }
        Pill {
            id:musicShortcut
            objectName:"openMusic"
            visible:jarvis.visible && !sphere.activity && !!playback.track.enabled
            onVisibleChanged:updateMask.restart()
            anchors.left:jarvis.right
            anchors.leftMargin:10*u
            anchors.verticalCenter:jarvis.verticalCenter
            u:scene.u;gold:scene.gold
            height:jarvis.height
            hint:"Música";glyph:"music"
            color:hovered?Qt.tint("#1a0a0e",Qt.alpha(gold,.14)):"#ed130b0d"
            border.color:Qt.alpha(gold,.63)
            onTriggered:playback.control("panel")
        }
        MusicOrbit {
            id:wave
            objectName:"musicOrbit"
            x:scene.center-width/2
            y:scene.base+22*u-Math.min(19*u,scene.lift)
            width:Math.min(410*u,2*scene.spread-16*u);height:471*u-Math.max(0,scene.lift-19*u)
            visible:scene.musical
            u:scene.u;gold:scene.gold;deep:scene.deep
            player:playback
            assistant:sphere.title
            onOpenAssistant:sphere.open()
        }
        Item {
            id:instruments
            x:scene.swap?scene.center-(scene.slim?26*scene.u:scene.spread)-width:scene.center+(scene.slim?26*scene.u:scene.spread)
            y:scene.base+116*scene.u
            width:423*scene.u;height:300*scene.u
            Instrument {
                id:ram
                objectName:"ram"
                y:scene.flip?159*u:0
                width:parent.width;height:141*u
                title:"Memoria RAM";glyph:"chip";detail:deck.meters.ramText
                value:deck.meters.ram
                shortcut:"io.missioncenter.MissionCenter.desktop";destination:"Mission Center"
                u:scene.u;gold:scene.gold;deep:scene.deep
                onMenuRequested:desk.openDrawer(true)
            }
            Instrument {
                id:disk
                objectName:"disk"
                width:parent.width;height:141*u
                y:scene.flip?0:159*u
                title:"Almacenamiento";glyph:"disk";detail:deck.meters.diskText
                value:deck.meters.disk
                shortcut:"org.kde.filelight.desktop";destination:"Filelight"
                u:scene.u;gold:scene.gold;deep:scene.deep
                onMenuRequested:desk.openDrawer(true)
            }
        }
        MouseArea {
            visible:scene.modal
            anchors.fill:parent;acceptedButtons:Qt.AllButtons
            onClicked:scene.dismiss()
        }
        Loader {
            id:actions
            active:scene.modal
            x:Math.max(13,Math.min(scene.width-width-13,scene.cursor.x))
            y:Math.max(13,Math.min(scene.height-height-112*scene.u,scene.cursor.y))
            sourceComponent: Component {ActionMenu {owner:scene;u:scene.u;gold:scene.gold}}
        }
        Rectangle {
            visible:scene.message.length>0
            anchors.horizontalCenter:parent.horizontalCenter
            width:Math.min(parent.width-30,body.implicitWidth+46*scene.u)
            height:48*scene.u
            y:scene.base+65*scene.u
            radius:height/2
            color:"#fa221013";border.color:Qt.alpha(scene.gold,.62)
            Caption {
                id:body;anchors.centerIn:parent;text:scene.message;color:scene.gold
                font.pixelSize:17*scene.u;width:parent.width-25*scene.u;horizontalAlignment:Text.AlignHCenter
            }
        }
    }
}
