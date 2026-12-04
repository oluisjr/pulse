import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtWebEngine

Item {
    id: viewerRoot
    objectName: "pulse3DViewer"
    property var theme
    property var deviceHotspots: []
    property string calibratingButton: ""
    property string message: "Carregando modelo 3D…"
    property bool ready: false
    signal controlPicked(string key, real clickX, real clickY)
    signal use2d()

    function isViewerUrl(candidate) {
        try { return decodeURIComponent(String(candidate)) === decodeURIComponent(viewer3dUrl.toString()) }
        catch (e) { return false }
    }

    // The official viewer needs browser storage for its embedded frame.
    // A named profile also gives it a writable cache in the current user's account.
    WebEngineProfile {
        id: viewerProfile
        storageName: "Pulse3D"
        persistentCookiesPolicy: WebEngineProfile.AllowPersistentCookies
    }

    WebEngineView {
        id: web
        anchors.fill: parent
        url: viewer3dUrl
        profile: viewerProfile
        backgroundColor: "#101928"
        settings.localStorageEnabled: true
        settings.localContentCanAccessRemoteUrls: true
        settings.localContentCanAccessFileUrls: false
        settings.javascriptCanOpenWindows: false
        onJavaScriptConsoleMessage: function(level, message, lineNumber, sourceID) {
            var prefix = "PULSE_VIEWER_V1:"
            if (message.indexOf(prefix) !== 0 || !viewerRoot.isViewerUrl(sourceID))
                return
            var event
            try { event = JSON.parse(message.substring(prefix.length)) } catch (e) { return }
            if (event.type === "ready") {
                viewerRoot.ready = true
                viewerRoot.message = "Arraste para girar o mouse."
                timeout.stop()
            } else if (event.type === "error") {
                viewerRoot.ready = false
                viewerRoot.message = event.reason === "network"
                        ? "Não foi possível acessar o Sketchfab. Confira a rede ou use 2D."
                        : "O Sketchfab não conseguiu abrir o modelo. Tente recarregar ou use 2D."
                timeout.stop()
            } else if (event.type === "hit") {
                var hit = {node: event.node, position: event.position}
                if (viewerRoot.calibratingButton !== "") {
                    var name = viewerRoot.calibratingButton
                    if (backend.setModel3dPoint(name, hit)) {
                        viewerRoot.calibratingButton = ""
                        viewerRoot.message = "Ponto salvo. Calibre os demais botões para selecioná-los no modelo."
                    } else {
                        viewerRoot.message = "Não foi possível identificar esse ponto. Tente clicar novamente."
                    }
                    return
                }
                var key = backend.matchModel3dPoint(hit)
                if (key !== "") {
                    var x = typeof event.x === "number" ? event.x : width / 2
                    var y = typeof event.y === "number" ? event.y : height / 2
                    viewerRoot.controlPicked(key, isFinite(x) ? x : width / 2,
                                              isFinite(y) ? y : height / 2)
                } else {
                    viewerRoot.message = "Esse ponto ainda não está calibrado. Escolha um botão em Calibrar."
                }
            }
        }
        onLoadingChanged: function(loadRequest) {
            if (loadRequest.status === WebEngineView.LoadFailedStatus) {
                viewerRoot.ready = false
                viewerRoot.message = "Não foi possível abrir o visualizador. Use a imagem 2D."
                timeout.stop()
            }
        }
        onRenderProcessTerminated: function(status, exitCode) {
            viewerRoot.ready = false
            viewerRoot.message = "O visualizador 3D foi encerrado. Use a imagem 2D ou tente novamente."
        }
        onNavigationRequested: function(request) {
            // Keep the application's main frame on its bundled local page.
            // The embedded Sketchfab frame is loaded through its official API.
            if (request.isMainFrame && !viewerRoot.isViewerUrl(request.url))
                request.reject()
        }
    }
    Timer {
        id: timeout
        interval: 30000
        running: true
        onTriggered: if (!viewerRoot.ready)
            viewerRoot.message = "O 3D está demorando. Você pode usar a imagem 2D."
    }

    Rectangle {
        anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 10
        width: Math.min(parent.width - 20, 480); height: infoCol.implicitHeight + 18
        radius: 10; color: "#e8121d30"; border.color: "#496279"; border.width: 1
        Column {
            id: infoCol
            anchors.fill: parent; anchors.margins: 9; spacing: 7
            Text {
                width: parent.width; text: viewerRoot.message; wrapMode: Text.WordWrap
                color: "#eef5fa"; font.pixelSize: 12
            }
            Flow {
                width: parent.width
                spacing: 8
                Button { text: "Calibrar"; enabled: viewerRoot.ready; onClicked: calibration.visible = !calibration.visible }
                Button { objectName: "pulseUse2D"; text: "Usar 2D"; onClicked: viewerRoot.use2d() }
                Button { text: "Recarregar"; onClicked: { viewerRoot.ready = false; viewerRoot.message = "Carregando modelo 3D…"; timeout.restart(); web.reload() } }
                Button { text: "Abrir no navegador"; onClicked: Qt.openUrlExternally("https://sketchfab.com/3d-models/logitech-mx-master-3s-e3f9cfe03c0e4aa79570cfd2402e65fd") }
            }
            Column {
                id: calibration
                visible: false; width: parent.width; spacing: 6
                Text {
                    width: parent.width
                    text: viewerRoot.calibratingButton === ""
                          ? "Escolha um controle e depois clique nele no modelo. Repita para pelo menos dois."
                          : "Clique no controle selecionado no modelo."
                    color: "#d0e1eb"; font.pixelSize: 11; wrapMode: Text.WordWrap
                }
                Flow {
                    width: parent.width; spacing: 4
                    Repeater {
                        model: viewerRoot.deviceHotspots
                        delegate: Button {
                            required property var modelData
                            readonly property string key: String(modelData.buttonKey || "")
                            text: lm.trButton(String(modelData.label || key)) +
                                  (backend.model3dPoints[key] ? " ✓" : "")
                            highlighted: viewerRoot.calibratingButton === key
                            onClicked: { viewerRoot.calibratingButton = key; viewerRoot.message = "Clique em " + lm.trButton(String(modelData.label || key)) + " no modelo." }
                        }
                    }
                }
                Button { text: "Limpar calibração"; onClicked: { backend.clearModel3dPoints(); viewerRoot.calibratingButton = ""; viewerRoot.message = "Calibração apagada." } }
            }
        }
    }
    Rectangle {
        anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.margins: 8
        width: credits.implicitWidth + 16; height: 24; radius: 6; color: "#d5111b2a"
        Text { id: credits; anchors.centerIn: parent; text: "Modelo: Krystian / Sketchfab"; font.pixelSize: 10; color: "#eef5fa" }
    }
}
