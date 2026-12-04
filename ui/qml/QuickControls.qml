import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Window

// A separate tool window: it can be opened from the tray while Pulse is hidden.
Window {
    id: quick
    objectName: "pulseQuickControls"
    property var theme
    property var s: lm.strings
    signal openFullSettings()
    width: 390
    height: 355
    x: Math.max(0, Screen.desktopAvailableWidth - width - 20)
    y: Math.max(0, Screen.desktopAvailableHeight - height - 70)
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    transientParent: null
    color: "transparent"
    title: "Pulse"

    Rectangle {
        anchors.fill: parent
        radius: 24
        color: quick.theme.bgElevated
        border.width: 1
        border.color: quick.theme.border
        Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 22 }
            height: 1
            color: Qt.rgba(1, 1, 1, uiState.darkMode ? 0.12 : 0.75)
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                Rectangle {
                    Layout.preferredWidth: 39; Layout.preferredHeight: 39; radius: 14
                    color: quick.theme.accentDim
                    Image { anchors.centerIn: parent; width: 24; height: 24; source: "../../images/icons/pulse-mark.svg"; fillMode: Image.PreserveAspectFit }
                }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 1
                    Text { text: s["quick.title"] || "Quick controls"; color: quick.theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 17; bold: true } }
                    Text { text: backend.mouseConnected ? backend.deviceDisplayName : (s["quick.disconnected"] || "Mouse disconnected"); color: quick.theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 11 } elide: Text.ElideRight; Layout.fillWidth: true }
                }
                ToolButton { text: "✕"; Accessible.name: s["dialog.close"] || "Close"; onClicked: quick.hide() }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: quick.theme.border }
            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 3
                    Text { text: s["quick.pointer"] || "Pointer speed"; color: quick.theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 13; bold: true } }
                    Text { text: backend.hidFeaturesReady ? (s["quick.pointer_help"] || "Higher values move the pointer faster.") : (s["quick.connect_help"] || "Connect the mouse to change this."); color: quick.theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 11 } }
                }
                Rectangle {
                    Layout.preferredWidth: 80; Layout.preferredHeight: 31; radius: 10; color: quick.theme.accentDim
                    Text { anchors.centerIn: parent; text: Math.round(dpiSlider.value) + " DPI"; color: quick.theme.accent; font { family: uiState.fontFamily; pixelSize: 11; bold: true } }
                }
            }
            Slider {
                id: dpiSlider
                Layout.fillWidth: true
                from: backend.deviceDpiMin; to: backend.deviceDpiMax
                stepSize: 50
                value: backend.dpi
                enabled: backend.hidFeaturesReady
                Accessible.name: s["quick.pointer"] || "Pointer speed"
                onMoved: applyDpi.restart()
                Timer { id: applyDpi; interval: 250; onTriggered: if (backend.hidFeaturesReady) backend.setDpi(Math.round(dpiSlider.value)) }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: quick.theme.border }
            RowLayout {
                objectName: "pulseQuickSmartShiftRow"
                Layout.fillWidth: true
                Layout.maximumWidth: Infinity
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 3
                    Text { text: "SmartShift"; color: quick.theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 13; bold: true } }
                    Text {
                        text: !backend.hidFeaturesReady ? (s["quick.connect_help"] || "Connect the mouse to change this.")
                              : backend.smartShiftSupported && backend.deviceHasSmartShift ? (s["quick.smartshift_help"] || "Switch wheel modes automatically.")
                              : (s["quick.not_supported"] || "Not available on this device.")
                        color: quick.theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 11 }
                    }
                }
                Item { Layout.fillWidth: true }
                Switch {
                    objectName: "pulseQuickSmartShift"
                    Layout.preferredWidth: 56
                    checked: backend.smartShiftEnabled
                    enabled: backend.hidFeaturesReady && backend.smartShiftSupported && backend.deviceHasSmartShift
                    Accessible.name: "SmartShift"
                    onClicked: backend.setSmartShiftEnabled(checked)
                }
            }
            Item { Layout.fillHeight: true }
            Button {
                objectName: "pulseQuickOpenSettings"
                Layout.fillWidth: true
                text: s["quick.open_settings"] || "Open all settings"
                contentItem: Text {
                    text: parent.text
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    color: quick.theme.accent
                    font { family: uiState.fontFamily; pixelSize: 12; bold: true }
                }
                background: Rectangle {
                    radius: 13
                    color: parent.down ? quick.theme.bgCardHover : quick.theme.accentDim
                    border.color: parent.activeFocus ? quick.theme.accent : quick.theme.border
                }
                onClicked: quick.openFullSettings()
            }
        }
    }
}
