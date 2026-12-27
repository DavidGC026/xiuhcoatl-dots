import QtQuick
import Quickshell.Io

// No shell parsing. Every argument reaches the local controller as one string.
Item {
    id: request
    visible:false
    readonly property bool busy: runner.running || awaiting
    property bool awaiting:false
    signal done(var result)
    function send(args) {
        if (busy) return false
        awaiting=true
        runner.command=[Hub.cli].concat(args.map(String))
        runner.running=true
        return true
    }
    Process {
        id:runner
        stdout: StdioCollector {
            id:response
            onStreamFinished:{
                let result
                try { result=JSON.parse(text) } catch(e) {
                    result={error:"No se obtuvo respuesta. Inténtalo otra vez."}
                }
                request.awaiting=false
                request.done(result)
            }
        }
    }
}
