pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Io
import "../"
import "../reusables"

// Teléfonos de Mis equipos. La lógica está en scripts/desktop/phones.py.
ColumnLayout {
    id: root
    Layout.fillWidth: true
    spacing: Scaler.s(12)
    signal closeRequested()
    property bool active: false
    property Item panel: null
    property var phones: []
    property var warnings: []
    property bool qrAvailable: false
    property string notice: ""
    property string operation: ""
    property bool connecting: false
    property string qrPath: ""
    property string target: ""
    readonly property string script: Caching.serpantinumDir + "/scripts/desktop/phones.py"

    onActiveChanged: {
        if (active) notice = "";
        else stopConnecting();
    }

    function run(args) {
        if (worker.running) return;
        operation = args[0];
        if (operation !== "status") notice = "";
        worker.command = ["python3", script].concat(args);
        worker.running = true;
    }
    function refresh() { run(["status"]); }
    function startConnecting() {
        notice = "";
        connecting = true;
        if (qrAvailable) pairing.running = true;
    }
    function stopConnecting() {
        connecting = false;
        pairing.running = false;
        qrPath = "";
        code.text = "";
        address.text = "";
    }
    function read(line) {
        try { return JSON.parse(line); }
        catch (e) { return { ok: false, message: "No se pudo leer la respuesta. Revisa que Python 3 esté instalado." }; }
    }

    Process {
        id: worker
        property bool succeeded: false
        onStarted: succeeded = false
        stdout: SplitParser {
            onRead: line => {
                const result = root.read(line);
                worker.succeeded = !!result.ok;
                if (result.phones) {
                    root.phones = result.phones;
                    root.warnings = result.warnings;
                    root.qrAvailable = result.qr;
                } else {
                    root.notice = result.message || "";
                }
            }
        }
        onExited: {
            if (root.operation === "pair-code" && succeeded) root.stopConnecting();
            // Lo que se acaba de abrir es una ventana normal y quedaría detrás del panel.
            if (["screen", "browse"].indexOf(root.operation) !== -1 && succeeded) root.closeRequested();
            if (["pair-code", "link"].indexOf(root.operation) !== -1) Qt.callLater(root.refresh);
        }
    }
    // Aparte: el QR espera hasta dos minutos y no debe bloquear los demás botones.
    Process {
        id: pairing
        command: ["python3", root.script, "pair-qr"]
        stdout: SplitParser {
            onRead: line => {
                if (!root.connecting) return;
                const result = root.read(line);
                if (result.qr) { root.qrPath = result.qr; return; }
                root.qrPath = "";
                root.notice = result.message || "";
                if (result.ok) { root.stopConnecting(); Qt.callLater(root.refresh); }
            }
        }
    }
    // Selector propio de la shell: una ventana aparte quedaría detrás del panel.
    FilePicker {
        id: chooser
        rootObj: root.panel
        multiple: true
        titleText: "Enviar archivos al teléfono"
        doneButtonText: selectedPaths.length > 1 ? "Enviar " + selectedPaths.length + " archivos" : "Enviar"
        places: [
            { name: "Carpeta personal", icon: "󰋜", path: StandardPaths.writableLocation(StandardPaths.HomeLocation) },
            { name: "Descargas", icon: "󰇚", path: StandardPaths.writableLocation(StandardPaths.DownloadLocation) },
            { name: "Imágenes", icon: "󰋩", path: StandardPaths.writableLocation(StandardPaths.PicturesLocation) },
            { name: "Videos", icon: "󰕧", path: StandardPaths.writableLocation(StandardPaths.MoviesLocation) },
            { name: "Documentos", icon: "󰈙", path: StandardPaths.writableLocation(StandardPaths.DocumentsLocation) }
        ]
        onFilesSelected: paths => root.run(["send", root.target].concat(paths))
    }

    component Field: TextField {
        id: field
        color: ThemeBackend.text
        palette.placeholderText: ThemeBackend.subtext0
        selectByMouse: true
        background: Rectangle { color: ThemeBackend.surface0; radius: 6; border.color: field.activeFocus ? DvgEstilo.oro : ThemeBackend.surface1 }
    }

    RowLayout {
        Layout.fillWidth: true
        EquiposTexto { text: "Teléfonos"; color: DvgEstilo.oro; font.pixelSize: Scaler.s(18) }
        EquiposBoton { text: worker.running && root.operation === "search" ? "Buscando…" : "Buscar teléfonos"; enabled: !worker.running; onClicked: root.run(["search"]) }
        EquiposBoton { text: root.connecting ? "Cancelar" : "Conectar teléfono"; onClicked: root.connecting ? root.stopConnecting() : root.startConnecting() }
    }
    EquiposTexto { visible: text !== ""; text: root.notice; color: DvgEstilo.oro }

    Rectangle {
        visible: root.connecting
        Layout.fillWidth: true
        implicitHeight: steps.implicitHeight + Scaler.s(28)
        color: ThemeBackend.surface0
        border.color: DvgEstilo.oro
        radius: Scaler.s(8)
        RowLayout {
            id: steps
            anchors.fill: parent
            anchors.margins: Scaler.s(14)
            spacing: Scaler.s(16)
            Rectangle {
                visible: root.qrPath !== ""
                Layout.alignment: Qt.AlignTop
                implicitWidth: Scaler.s(190)
                implicitHeight: Scaler.s(190)
                color: "white"
                radius: Scaler.s(6)
                Image {
                    anchors.fill: parent
                    anchors.margins: Scaler.s(4)
                    source: root.qrPath !== "" ? "file://" + root.qrPath : ""
                    cache: false
                    smooth: false
                    fillMode: Image.PreserveAspectFit
                    Accessible.name: "Código QR para vincular el teléfono"
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Scaler.s(9)
                EquiposTexto { text: "En el teléfono, en la misma red Wi-Fi"; font.bold: true }
                EquiposTexto { text: "1. Abre Ajustes › Opciones de desarrollador › Depuración inalámbrica y actívala.\n2. Elige «Vincular dispositivo con código QR» y lee este código" + (root.qrPath !== "" ? "." : ", o usa el código de seis números.") }
                EquiposTexto { text: "Si no ves las Opciones de desarrollador, toca siete veces el número de compilación en la información del teléfono."; color: ThemeBackend.subtext0; font.pixelSize: Scaler.s(12) }
                EquiposTexto { text: "¿Prefieres el código de vinculación? Déjalo abierto en el teléfono y escríbelo aquí:" }
                RowLayout {
                    Layout.fillWidth: true
                    Field { id: code; Layout.preferredWidth: Scaler.s(110); placeholderText: "Código"; inputMethodHints: Qt.ImhDigitsOnly }
                    Field { id: address; Layout.fillWidth: true; placeholderText: "Dirección IP y puerto (opcional)" }
                    EquiposBoton { text: worker.running && root.operation === "pair-code" ? "Vinculando…" : "Vincular"; enabled: !worker.running && code.text.trim() !== ""; onClicked: root.run(["pair-code", code.text.trim(), "--address=" + address.text.trim()]) }
                }
                EquiposTexto { text: "Vincular da a este equipo control del teléfono. Puedes retirarlo desde la misma pantalla de Depuración inalámbrica."; color: ThemeBackend.subtext0; font.pixelSize: Scaler.s(12) }
            }
        }
    }

    Repeater {
        model: root.phones
        delegate: Rectangle {
            id: card
            required property var modelData
            readonly property var can: modelData.can
            Layout.fillWidth: true
            implicitHeight: cardColumn.implicitHeight + Scaler.s(24)
            color: ThemeBackend.surface0
            radius: Scaler.s(8)
            ColumnLayout {
                id: cardColumn
                anchors.fill: parent
                anchors.margins: Scaler.s(12)
                spacing: Scaler.s(8)
                RowLayout {
                    Layout.fillWidth: true
                    Rectangle { implicitWidth: Scaler.s(8); implicitHeight: Scaler.s(8); radius: width / 2; color: card.modelData.online ? ThemeBackend.green : ThemeBackend.overlay0; Accessible.name: card.modelData.online ? "Conectado" : "Desconectado" }
                    EquiposTexto { text: card.modelData.name + (card.modelData.android ? " · Android " + card.modelData.android : ""); font.bold: true }
                    EquiposTexto {
                        visible: !!card.modelData.battery
                        Layout.fillWidth: false
                        text: card.modelData.battery ? "Batería " + card.modelData.battery.level + " %" + (card.modelData.battery.charging ? " · cargando" : "") : ""
                        color: card.modelData.battery && card.modelData.battery.level <= 15 && !card.modelData.battery.charging ? ThemeBackend.red : ThemeBackend.subtext0
                    }
                }
                EquiposTexto { text: card.modelData.detail; color: ThemeBackend.subtext0; font.pixelSize: Scaler.s(12) }
                Flow {
                    visible: card.modelData.online || card.can.link
                    Layout.fillWidth: true
                    spacing: Scaler.s(8)
                    EquiposBoton { visible: card.can.screen; enabled: !worker.running; text: "Ver pantalla"; onClicked: root.run(["screen", card.modelData.id]) }
                    EquiposBoton { visible: card.can.send; enabled: !worker.running; text: "Enviar archivos"; onClicked: { root.target = card.modelData.id; chooser.openWithOptionalPath(""); } }
                    EquiposBoton { visible: card.can.browse; enabled: !worker.running; text: "Ver archivos"; onClicked: root.run(["browse", card.modelData.id]) }
                    EquiposBoton { visible: card.can.ring; enabled: !worker.running; text: "Hacer sonar"; onClicked: root.run(["ring", card.modelData.id]) }
                    EquiposBoton { visible: card.can.link; enabled: !worker.running; text: "Vincular KDE Connect"; onClicked: root.run(["link", card.modelData.id]) }
                }
            }
        }
    }
    EquiposTexto { visible: !root.phones.length && !root.connecting; text: "No hay teléfonos conectados. Pulsa «Conectar teléfono» la primera vez, o «Buscar teléfonos» si ya lo vinculaste."; color: ThemeBackend.subtext0 }
    EquiposTexto { visible: root.warnings.length > 0; text: root.warnings.join("\n"); color: ThemeBackend.subtext0; font.pixelSize: Scaler.s(12) }
}
