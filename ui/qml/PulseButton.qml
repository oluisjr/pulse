import QtQuick
import QtQuick.Controls
import "Theme.js" as Theme

Button {
    id: control
    readonly property var pulseTheme: Theme.palette(uiState.darkMode)
    property bool primary: false
    implicitWidth: Math.max(76, label.implicitWidth + 28)
    implicitHeight: 40
    opacity: enabled ? 1 : 0.45
    contentItem: Text {
        id: label
        text: control.text
        color: control.primary ? control.pulseTheme.bgSidebar : control.pulseTheme.textPrimary
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        font { family: uiState.fontFamily; pixelSize: 12; bold: control.primary }
    }
    background: Rectangle {
        radius: 13
        color: control.primary ? control.pulseTheme.accent
              : control.down || control.hovered ? control.pulseTheme.bgCardHover : control.pulseTheme.bgCard
        border.color: control.activeFocus ? control.pulseTheme.accent : control.pulseTheme.border
        border.width: control.activeFocus ? 2 : 1
    }
}
