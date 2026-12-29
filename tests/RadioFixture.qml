// SPDX-License-Identifier: GPL-3.0-or-later
// Solo se copia al perfil aislado. No se distribuye con el escritorio.
import QtQuick
import Quickshell.Bluetooth

Item {
    id:mock
    required property var radio
    property bool enabled:true
    property bool discovering:false
    property int state:BluetoothAdapterState.Enabled
    property string requestKind:"RequestConfirmation"
    property bool fail:false
    property int scans:0
    property int stops:0
    property int approvals:0
    property alias headphones:audio
    property alias keyboard:keys
    property alias mouse:mouse
    property alias phone:phone
    property alias speaker:speaker
    property alias gamepad:pad
    property var devices:QtObject {property var values:[audio,mouse,keys,speaker,phone,pad]}
    component Device:QtObject {
        property string name:""
        property string icon:""
        property string address:""
        property bool connected:false
        property bool paired:false
        property bool bonded:false
        property bool trusted:false
        property bool blocked:false
        property bool batteryAvailable:false
        property real battery:0
    }
    Device { id:audio; name:"Auriculares DVG"; icon:"audio-headset"; connected:true; paired:true; batteryAvailable:true; battery:.84; address:"02:00:00:00:00:01" }
    Device { id:mouse; name:"Ratón inalámbrico"; icon:"input-mouse"; connected:true; paired:true; batteryAvailable:true; battery:.62; address:"02:00:00:00:00:02" }
    Device { id:keys; name:"Teclado mecánico"; icon:"input-keyboard"; paired:true; address:"02:00:00:00:00:03" }
    Device { id:speaker; name:"Bocina del estudio"; icon:"audio-speakers"; paired:true; address:"02:00:00:00:00:04" }
    Device { id:phone; name:"Teléfono de prueba"; icon:"phone"; address:"02:00:00:00:00:05" }
    Device { id:pad; name:"Mando inalámbrico"; icon:"input-gaming"; address:"02:00:00:00:00:06" }
    Connections {
        target:mock.radio
        function onRequested(action,d,value) {
            if (action==="scan") {mock.scans++;mock.discovering=true;return}
            if (action==="stop") {mock.stops++;mock.discovering=false;return}
            if (mock.fail) { mock.radio.finish("Failed");return }
            if (action==="pair") {
                mock.radio.receive(JSON.stringify({event:"prompt",kind:mock.requestKind,id:1,code:"036751"}))
                return
            }
            if (action==="on" || action==="off") mock.enabled=action==="on"
            if (action==="disconnect" || action==="forget") d.connected=false
            if (action==="forget") d.paired=false
            if (action==="connect") d.connected=true
            if (action==="rename") d.name=value.trim()
            if (action==="trust" || action==="untrust") d.trusted=action==="trust"
            if (action==="unblock") d.blocked=false
            mock.radio.finish("")
        }
        function onAnswered(answer) {
            if (answer.accept) {
                mock.approvals++
                mock.radio.selected.paired=true
                mock.radio.finish("")
            }
        }
    }
}
