import QtQuick
import "Theme.js" as Theme

Rectangle {
    id: tab
    readonly property var theme: Theme.palette(uiState.darkMode)
    property string label: ""
    property string icon: ""
    property bool selected: false
    signal activated()

    implicitWidth: tabContent.implicitWidth + 28
    implicitHeight: 42
    radius: 14
    color: selected ? theme.accentDim : (hover.containsMouse ? theme.bgCardHover : "transparent")
    border.width: activeFocus ? 2 : 1
    border.color: activeFocus || selected ? theme.accent : "transparent"
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.checkable: true
    Accessible.checked: selected
    Accessible.onPressAction: activated()
    Keys.onReturnPressed: activated()
    Keys.onEnterPressed: activated()
    Keys.onSpacePressed: activated()
    Behavior on color { ColorAnimation { duration: 140 } }

    Row {
        id: tabContent
        anchors.centerIn: parent
        spacing: 9
        AppIcon {
            width: 17; height: 17
            anchors.verticalCenter: parent.verticalCenter
            name: tab.icon
            iconColor: tab.selected ? tab.theme.accent : tab.theme.textSecondary
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: tab.label
            color: tab.selected ? tab.theme.accent : tab.theme.textSecondary
            font { family: uiState.fontFamily; pixelSize: 12; bold: tab.selected }
        }
    }
    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tab.activated()
    }
}
