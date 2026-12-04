import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window

// A separate tool window: it can be opened from the tray while Pulse is hidden.
Window {
    id: quick
    objectName: "pulseQuickControls"
    property var theme
    signal openFullSettings()
    width: 370
    height: 340
    x: Math.max(0, Screen.desktopAvailableWidth - width - 20)
    y: Math.max(0, Screen.desktopAvailableHeight - height - 70)
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    transientParent: null
    color: "transparent"
    title: "Pulse"

    Rectangle {
        anchors.fill: parent
        radius: 22
        color: quick.theme.bgElevated
        border.width: 1
        border.color: quick.theme.border

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    spacing: 2
                    Text { text: "Pulse"; color: quick.theme.textPrimary; font.pixelSize: 19; font.bold: true }
                    Text { text: backend.mouseConnected ? backend.deviceDisplayName : "Mouse desconectado"; color: quick.theme.textSecondary; font.pixelSize: 11 }
                }
                Item { Layout.fillWidth: true }
                ToolButton { text: "✕"; Accessible.name: "Fechar"; onClicked: quick.hide() }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: quick.theme.border }
            RowLayout {
                Layout.fillWidth: true
                Text { text: "Velocidade do ponteiro"; color: quick.theme.textPrimary; font.pixelSize: 13; font.bold: true }
                Item { Layout.fillWidth: true }
                Text { text: Math.round(dpiSlider.value) + " DPI"; color: quick.theme.accent; font.pixelSize: 12 }
            }
            Slider {
                id: dpiSlider
                Layout.fillWidth: true
                from: backend.deviceDpiMin; to: backend.deviceDpiMax
                stepSize: 50
                value: backend.dpi
                enabled: backend.hidFeaturesReady
                onMoved: applyDpi.restart()
                Timer { id: applyDpi; interval: 250; onTriggered: backend.setDpi(Math.round(dpiSlider.value)) }
            }
            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Text { text: "SmartShift"; color: quick.theme.textPrimary; font.pixelSize: 13; font.bold: true }
                    Text { text: backend.smartShiftSupported ? "Troca automática da rolagem" : "Indisponível neste dispositivo"; color: quick.theme.textSecondary; font.pixelSize: 11 }
                }
                Switch {
                    checked: backend.smartShiftEnabled
                    enabled: backend.hidFeaturesReady && backend.smartShiftSupported
                    Accessible.name: "SmartShift"
                    onToggled: backend.setSmartShiftEnabled(checked)
                }
            }
            Item { Layout.fillHeight: true }
            Button {
                Layout.fillWidth: true
                text: "Abrir configurações completas"
                onClicked: quick.openFullSettings()
            }
        }
    }
}
