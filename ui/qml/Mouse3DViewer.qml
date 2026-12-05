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
    property var pendingHit: null
    property real pendingX: 0
    property real pendingY: 0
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
                var x = typeof event.x === "number" && isFinite(event.x) ? event.x : width / 2
                var y = typeof event.y === "number" && isFinite(event.y) ? event.y : height / 2
                if (viewerRoot.calibratingButton !== "") {
                    var name = viewerRoot.calibratingButton
                    if (backend.setModel3dPoint(name, hit)) {
                        viewerRoot.calibratingButton = ""
                        calibration.visible = false
                        viewerRoot.message = "Ponto salvo. Clique em outro botão para configurá-lo."
                        viewerRoot.controlPicked(name, x, y)
                    } else {
                        viewerRoot.message = "Não foi possível identificar esse ponto. Tente clicar novamente."
                    }
                    return
                }
                var key = backend.matchModel3dPoint(hit)
                if (key !== "") {
                    calibration.visible = false
                    viewerRoot.pendingHit = null
                    viewerRoot.controlPicked(key, x, y)
                } else {
                    viewerRoot.pendingHit = hit
                    viewerRoot.pendingX = x
                    viewerRoot.pendingY = y
                    viewerRoot.message = "Qual botão você clicou? Identifique-o uma vez para configurar sua ação."
                    calibration.visible = true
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

    // Show status only while loading or on error; the model remains unobstructed.
    Rectangle {
        visible: !viewerRoot.ready
        anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter; anchors.topMargin: 10
        width: Math.min(parent.width - 20, statusText.implicitWidth + 24); height: 30
        radius: 10; color: "#d5111b2a"
        Text { id: statusText; anchors.centerIn: parent; text: viewerRoot.message; color: "#eef5fa"; font.pixelSize: 11; elide: Text.ElideRight; width: Math.min(implicitWidth, parent.width - 20) }
    }

    Rectangle {
        id: calibration
        objectName: "pulse3DCalibration"
        visible: false
        anchors.right: parent.right; anchors.bottom: toolbar.top; anchors.margins: 8
        width: Math.min(parent.width - 16, 400); height: calibrationContent.implicitHeight + 20
        radius: 12; color: "#ef121d30"; border.color: "#496279"
        Column {
            id: calibrationContent
            anchors.fill: parent; anchors.margins: 10; spacing: 7
            Text {
                width: parent.width; color: "#eef5fa"; font.pixelSize: 12; wrapMode: Text.WordWrap
                text: viewerRoot.pendingHit ? "Qual botão você clicou? Escolha abaixo para configurar sua ação."
                      : viewerRoot.calibratingButton === "" ? "Escolha um botão e clique nele no modelo para identificá-lo."
                      : "Agora clique no botão escolhido no modelo."
            }
            Flow {
                width: parent.width; spacing: 4
                Repeater {
                    model: viewerRoot.deviceHotspots
                    delegate: Button {
                        required property var modelData
                        readonly property string key: String(modelData.buttonKey || "")
                        text: lm.trButton(String(modelData.label || key)) + (backend.model3dPoints[key] ? " ✓" : "")
                        highlighted: viewerRoot.calibratingButton === key
                        onClicked: {
                            if (viewerRoot.pendingHit) {
                                if (backend.setModel3dPoint(key, viewerRoot.pendingHit)) {
                                    viewerRoot.pendingHit = null
                                    viewerRoot.calibratingButton = ""
                                    calibration.visible = false
                                    viewerRoot.controlPicked(key, viewerRoot.pendingX, viewerRoot.pendingY)
                                } else viewerRoot.message = "Não foi possível identificar esse ponto."
                            } else {
                                viewerRoot.calibratingButton = key
                                viewerRoot.message = "Clique no botão escolhido no modelo."
                            }
                        }
                    }
                }
            }
            Row {
                spacing: 8
                Button { text: "Limpar pontos"; onClicked: { backend.clearModel3dPoints(); viewerRoot.pendingHit = null; viewerRoot.calibratingButton = "" } }
                Button { text: "Fechar"; onClicked: { calibration.visible = false; viewerRoot.pendingHit = null; viewerRoot.calibratingButton = "" } }
            }
        }
    }
    Row {
        id: toolbar
        objectName: "pulse3DToolbar"
        anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.margins: 8
        spacing: 4; height: 24
        Repeater {
            model: ["Identificar", "Usar 2D", "Recarregar", "Abrir ↗"]
            delegate: Rectangle {
                required property string modelData
                required property int index
                height: 24; width: toolbarText.implicitWidth + 16; radius: 6
                color: toolbarMouse.containsMouse ? "#ed385268" : "#d5111b2a"
                opacity: index === 0 && !viewerRoot.ready ? 0.55 : 1
                Text { id: toolbarText; anchors.centerIn: parent; text: modelData; font.pixelSize: 10; color: "#eef5fa" }
                MouseArea {
                    id: toolbarMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (index === 0 && viewerRoot.ready) { viewerRoot.pendingHit = null; viewerRoot.calibratingButton = ""; calibration.visible = !calibration.visible }
                        else if (index === 1) viewerRoot.use2d()
                        else if (index === 2) { viewerRoot.ready = false; viewerRoot.message = "Carregando modelo 3D…"; timeout.restart(); web.reload() }
                        else if (index === 3) Qt.openUrlExternally("https://sketchfab.com/3d-models/logitech-mx-master-3s-e3f9cfe03c0e4aa79570cfd2402e65fd")
                    }
                }
            }
        }
    }
    Rectangle {
        anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.margins: 8
        width: credits.implicitWidth + 16; height: 24; radius: 6; color: "#d5111b2a"
        Text { id: credits; anchors.centerIn: parent; text: "Modelo: Krystian / Sketchfab"; font.pixelSize: 10; color: "#eef5fa" }
    }
}
