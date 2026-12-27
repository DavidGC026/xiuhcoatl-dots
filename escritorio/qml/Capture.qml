// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

Item {
    id: root
    focus: true
    readonly property bool current: actionState.monitor === displayInfo.name
    readonly property bool video: actionState.video
    readonly property string mode: actionState.mode
    readonly property color gold: "#ffda88"
    readonly property color accent: video ? "#ff667c" : gold
    readonly property var windows: displayInfo.windows
    property int selectedWindow: -1
    property int highlighted: -1
    property string waitingFor: ""
    readonly property int target: selectedWindow >= 0 ? selectedWindow : Math.max(0,highlighted)
    readonly property var picked: windows[target] || null
    property rect region: Qt.rect(0,0,0,0)
    readonly property rect area: {
        if (!current) return Qt.rect(0,0,0,0)
        if (mode==="screen") return Qt.rect(0,0,width,height)
        if (mode==="window") return picked ? Qt.rect(picked.x,picked.y,picked.w,picked.h) : Qt.rect(0,0,0,0)
        return region
    }
    readonly property bool windowPhoto: current && mode==="window" && !video && picked!==null
    readonly property bool windowError: windowPhoto && windowStill.status===Image.Error
    onPickedChanged:waitingFor=""
    onWindowPhotoChanged:waitingFor=""
    readonly property bool valid: area.width >= (video ? 2 : 1) && area.height >= (video ? 2 : 1)
                                  && (!windowPhoto || windowStill.status===Image.Ready)
    readonly property bool busy: pointer.pressed && mode==="region"
    readonly property string dimensions: {
        if (!valid) return ""
        if (windowPhoto) return windowStill.sourceSize.width+" × "+windowStill.sourceSize.height
        // Window video is padded by FFmpeg. wf-recorder trims the last odd
        // pixel after scaling. Neither operation changes the original crop.
        if (mode==="window") {
            let w=Math.round(picked.width*displayInfo.scale), h=Math.round(picked.height*displayInfo.scale)
            return (w+w%2)+" × "+(h+h%2)
        }
        const sx=frameSize.width/width, sy=frameSize.height/height
        let w=Math.round((area.x+area.width)*sx)-Math.round(area.x*sx)
        let h=Math.round((area.y+area.height)*sy)-Math.round(area.y*sy)
        if (video) { w-=w%2; h-=h%2 }
        return w+" × "+h
    }
    property bool upper: false
    property bool movedBar: false
    function bringHere() {
        if (!current) actionState.monitor=displayInfo.name
    }
    function clamp(n,a,b) { return Math.max(a,Math.min(b,n)) }
    function chooseMode(choice) {
        toolbox.audioList=false
        actionState.mode=choice
        if (choice==="window") {
            if (!windows.length) selectedWindow=-1
            highlighted=-1
        }
        if (choice==="screen" && !movedBar) upper=false
        placeBar()
    }
    function placeBar() {
        if (movedBar || !valid || mode==="screen") return
        const margin=toolbox.height*toolbox.scale+62
        if (area.y+area.height>height-margin && area.y>=margin) upper=true
        else if (area.y<margin && area.y+area.height<=height-margin) upper=false
    }
    function shiftBar() {
        upper=!upper
        movedBar=true
    }
    function selectNext(step) {
        if (mode==="window" && windows.length>1)
            selectedWindow=(target+step+windows.length)%windows.length
        else {
            const choices=["region","screen","window"]
            chooseMode(choices[(choices.indexOf(mode)+step+3)%3])
        }
    }
    function confirm() {
        if (windowPhoto && windowStill.status===Image.Loading) {
            waitingFor=picked.id
            return
        }
        if (current && valid && !busy) session.commit(displayInfo.name,area,mode==="window" ? target : -1)
    }
    Keys.onPressed: event => {
        const key=event.key
        const step=event.modifiers & Qt.ShiftModifier ? 10 : 1
        event.accepted=true
        if (key===Qt.Key_Escape || key===Qt.Key_Print) session.cancel()
        else if (busy) return
        else if (key===Qt.Key_Return || key===Qt.Key_Enter) confirm()
        else if (key===Qt.Key_Space) shiftBar()
        else if (key===Qt.Key_C) toolbox.setVideo(false)
        else if (key===Qt.Key_G) toolbox.setVideo(true)
        else if (key===Qt.Key_E && !video) actionState.edit=!actionState.edit
        else if (key===Qt.Key_R || key===Qt.Key_1) chooseMode("region")
        else if (key===Qt.Key_P || key===Qt.Key_2) chooseMode("screen")
        else if (key===Qt.Key_V || key===Qt.Key_3) chooseMode("window")
        else if (key===Qt.Key_Tab || key===Qt.Key_Backtab) selectNext(key===Qt.Key_Backtab ? -1 : 1)
        else if (key===Qt.Key_Delete || key===Qt.Key_Backspace) {
            if (mode==="region") region=Qt.rect(0,0,0,0)
            if (mode==="window") selectedWindow=-1
        } else if ([Qt.Key_Left,Qt.Key_Right,Qt.Key_Up,Qt.Key_Down].includes(key)) {
            const dx=key===Qt.Key_Left ? -step : key===Qt.Key_Right ? step : 0
            const dy=key===Qt.Key_Up ? -step : key===Qt.Key_Down ? step : 0
            if (mode!=="region") selectNext(dx+dy<0 ? -1 : 1)
            else if (!valid) region=Qt.rect(Math.floor(width/4),Math.floor(height/4),Math.floor(width/2),Math.floor(height/2))
            else if (event.modifiers & Qt.ControlModifier)
                region=Qt.rect(area.x,area.y,clamp(area.width+dx,2,width-area.x),clamp(area.height+dy,2,height-area.y))
            else region=Qt.rect(clamp(area.x+dx,0,width-area.width),clamp(area.y+dy,0,height-area.height),area.width,area.height)
        } else { event.accepted=false; return }
        if (mode==="region") placeBar()
    }

    // All controls and the dimmer are drawn above the single unmodified frame.
    Image {
        anchors.fill: parent
        source: "image://still/display"
        visible: !root.video
        cache: false
        smooth: false
    }
    Image {
        id:windowStill
        visible:root.windowPhoto && status===Image.Ready
        source:root.windowPhoto ? "image://still/window/"+root.picked.id : ""
        x:root.picked?.left ?? 0; y:root.picked?.top ?? 0
        width:root.picked?.width ?? 0; height:root.picked?.height ?? 0
        asynchronous:true
        cache:false
        smooth:false
        onStatusChanged:{
            if (status!==Image.Ready) return
            if (root.selectedWindow>=0) root.placeBar()
            if (root.waitingFor!=="" && root.waitingFor===root.picked?.id) {
                root.waitingFor=""
                root.confirm()
            }
        }
    }
    readonly property color shade: current ? valid ? "#80090409" : "#59090409" : "#96090409"
    Rectangle { width:root.width; height:root.area.y; color:root.shade }
    Rectangle { y:root.area.y; width:root.area.x; height:root.area.height; color:root.shade }
    Rectangle {
        x:root.area.x+root.area.width; y:root.area.y; width:root.width-x
        height:root.area.height; color:root.shade
    }
    Rectangle { y:root.area.y+root.area.height; width:root.width; height:root.height-y; color:root.shade }

    Item {
        id: outline
        visible: root.valid
        x:root.area.x; y:root.area.y; width:root.area.width; height:root.area.height
        Rectangle {
            anchors.fill: parent
            anchors.margins: root.mode==="screen" ? 2 : -2
            color:"transparent"; border.width:2; border.color:root.accent
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: root.mode==="screen" ? 1 : -3
            color:"transparent"; border.width:1; border.color:"#bb1d090c"
        }
        Repeater {
            model: root.mode==="region" ? 8 : 0
            delegate: Rectangle {
                required property int index
                readonly property int side: [0,1,2,2,2,1,0,0][index]
                readonly property int level: [0,0,0,1,2,2,2,1][index]
                x:Math.round(parent.width*side/2-width/2)
                y:Math.round(parent.height*level/2-height/2)
                visible:index%2===0 || (side===1 ? parent.width : parent.height)>58
                width:side===1 ? 26 : 12; height:level===1 ? 26 : 12
                radius:3; color:root.accent; border.width:1; border.color:"#42221b"
            }
        }
        Rectangle {
            id: measurement
            visible:root.mode!=="screen" && root.area.width>0
            color:"#f1160b10";border.color:Qt.alpha(root.accent,.63)
            height:34;radius:11;width:measure.implicitWidth+26
            x:root.clamp((parent.width-width)/2,6-parent.x,root.width-parent.x-width-6)
            y:parent.y>48 ? -46 : parent.y+parent.height+48<root.height ? parent.height+12 : 12
            Caption {
                id:measure
                anchors.centerIn:parent
                text:(root.mode==="window" && root.picked ? root.picked.label+"   ·   " : "")+root.dimensions+" px"
                color:root.accent; font.pixelSize:14
            }
        }
    }

    MouseArea {
        id:pointer
        anchors.fill:parent
        hoverEnabled:true; acceptedButtons:Qt.LeftButton | Qt.RightButton
        property point origin
        property rect startRect
        property string drag:""
        readonly property string edge: root.valid && root.mode==="region" ? locate(mouseX,mouseY) : ""
        function locate(px,py) {
            const a=root.region
            const x=px-a.x,y=py-a.y,w=a.width,h=a.height
            if(x < -10 || y < -10 || x>w+10 || y>h+10) return ""
            const edgeX=Math.min(9,w/4), edgeY=Math.min(9,h/4)
            const lr=x<=edgeX?"l":x>=w-edgeX?"r":""
            const tb=y<=edgeY?"t":y>=h-edgeY?"b":""
            return lr+tb || "move"
        }
        function hit(x,y) {
            return root.windows.findIndex(win=>x>=win.x && y>=win.y && x<win.x+win.w && y<win.y+win.h)
        }
        cursorShape: {
            if(root.mode==="window") return Qt.PointingHandCursor
            if(root.mode!=="region") return Qt.ArrowCursor
            const direction=pressed?drag:edge
            if(direction==="move") return pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
            if(direction==="l" || direction==="r") return Qt.SizeHorCursor
            if(direction==="t" || direction==="b") return Qt.SizeVerCursor
            if(direction==="lt" || direction==="rb") return Qt.SizeFDiagCursor
            if(direction==="rt" || direction==="lb") return Qt.SizeBDiagCursor
            return Qt.CrossCursor
        }
        onEntered: root.bringHere()
        onPressed: mouse=>{
            if(mouse.button===Qt.RightButton){session.cancel(); return}
            toolbox.audioList=false
            root.bringHere()
            if(root.mode==="window"){
                root.selectedWindow=hit(mouse.x,mouse.y)
                root.highlighted=root.selectedWindow
                return
            }
            if(root.mode!=="region") return
            origin=Qt.point(Math.round(mouse.x),Math.round(mouse.y))
            startRect=root.region
            drag=(mouse.modifiers & Qt.ControlModifier) ? "" : edge
            if(drag==="") root.region=Qt.rect(origin.x,origin.y,0,0)
        }
        function updateArea(mx,my){
            const px=root.clamp(Math.round(mx),0,width),py=root.clamp(Math.round(my),0,height)
            const a=startRect
            if(drag==="move"){
                root.region=Qt.rect(root.clamp(a.x+px-origin.x,0,width-a.width),
                                    root.clamp(a.y+py-origin.y,0,height-a.height),a.width,a.height)
                return
            }
            let x1=drag===""?origin.x:a.x, y1=drag===""?origin.y:a.y
            let x2=a.x+a.width, y2=a.y+a.height
            if (drag==="") { x2=px; y2=py }
            if (drag.includes("l")) x1=px
            if (drag.includes("r")) x2=px
            if (drag.includes("t")) y1=py
            if (drag.includes("b")) y2=py
            root.region=Qt.rect(Math.min(x1,x2),Math.min(y1,y2),Math.abs(x2-x1),Math.abs(y2-y1))
        }
        onPositionChanged: mouse=>{
            if(!root.current && !pressed) root.bringHere()
            if(root.mode==="window" && root.selectedWindow<0) {
                const under=hit(mouse.x,mouse.y)
                if (under>=0) root.highlighted=under
            }
            if(pressed && root.mode==="region") updateArea(mouse.x,mouse.y)
        }
        onReleased: mouse=>{
            if (mouse.button!==Qt.LeftButton) return
            if (root.mode==="region") updateArea(mouse.x,mouse.y)
            root.placeBar()
        }
        onDoubleClicked: mouse=>{
            if (mouse.button!==Qt.LeftButton) return
            if (root.mode==="screen" || (root.mode==="window" && hit(mouse.x,mouse.y)>=0)) root.confirm()
        }
    }
    CaptureBar {
        id:toolbox
        property real safeMargin:Math.min(66,Math.max(18,root.height*.045))
        view:root
        visible:root.current && !root.busy
        transformOrigin:Item.TopLeft
        scale:Math.min(1,(root.width-24)/width,(root.height-24)/(height+48))
        x:Math.round((root.width-width*scale)/2)
        y:Math.round(root.upper ? safeMargin : root.height-height*scale-safeMargin)
    }
}
