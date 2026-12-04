import QtQuick
import QtQuick.Controls
import "Theme.js" as Theme

ComboBox {
    id: control
    readonly property var pulseTheme: Theme.palette(uiState.darkMode)
    implicitHeight: 44
    font { family: uiState.fontFamily; pixelSize: 12 }
    leftPadding: 14
    rightPadding: 36
    Accessible.name: displayText

    contentItem: Text {
        text: control.displayText
        color: control.enabled ? control.pulseTheme.textPrimary : control.pulseTheme.textDim
        font: control.font
        leftPadding: control.leftPadding
        rightPadding: control.rightPadding
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    indicator: Text {
        x: control.width - width - 15
        y: (control.height - height) / 2 - 2
        text: control.down ? "⌃" : "⌄"
        color: control.pulseTheme.textSecondary
        font.pixelSize: 18
    }
    background: Rectangle {
        radius: 12
        color: control.pulseTheme.bgInput
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? control.pulseTheme.accent : control.pulseTheme.border
    }
}
