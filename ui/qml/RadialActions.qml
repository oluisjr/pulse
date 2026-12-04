import QtQuick

// Quick actions around the selected control. The complete action picker remains
// available below; choosing a direction on the thumb wheel uses that picker.
Item {
    id: ring
    property var theme
    property var labels
    property string currentAction: ""
    property var availableActions: []
    property bool allowGestures: false
    signal chosen(string actionId)
    signal moreRequested()

    width: 264
    height: 264

    function hasAction(id) {
        for (var i = 0; i < availableActions.length; i++)
            if (availableActions[i].id === id) return true
        return false
    }
    readonly property var options: {
        var candidates = [
            { id: "copy", icon: "⧉", label: labels["radial.copy"] },
            { id: "paste", icon: "▣", label: labels["radial.paste"] },
            { id: "undo", icon: "↶", label: labels["radial.undo"] },
            { id: "task_view", icon: "▦", label: labels["radial.task_view"] },
            { id: "gesture_swipe", icon: "✥", label: labels["radial.gestures"] },
            { id: "__custom__", icon: "⌨", label: labels["radial.shortcut"] },
        ]
        var result = []
        for (var i = 0; i < candidates.length; i++) {
            var candidate = candidates[i]
            if (candidate.id === "gesture_swipe" ? allowGestures : hasAction(candidate.id))
                result.push(candidate)
        }
        result.push({ id: "__more__", icon: "⋯", label: labels["radial.more"] })
        return result
    }

    Repeater {
        model: ring.options
        delegate: Rectangle {
            id: bubble
            required property int index
            required property var modelData
            readonly property real angle: -Math.PI / 2 + 2 * Math.PI * index / ring.options.length
            width: 68; height: 68; radius: 34
            x: ring.width / 2 + Math.cos(angle) * 97 - width / 2
            y: ring.height / 2 + Math.sin(angle) * 97 - height / 2
            color: ring.currentAction === modelData.id ? ring.theme.accent : ring.theme.bgCard
            border.width: 1
            border.color: bubble.activeFocus || bubbleMouse.containsMouse
                          ? ring.theme.accent : ring.theme.border
            scale: bubbleMouse.containsMouse || bubble.activeFocus ? 1.08 : 1.0
            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            focus: false
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: modelData.label || ""
            Accessible.onPressAction: bubble.activate()
            Keys.onReturnPressed: bubble.activate()
            Keys.onEnterPressed: bubble.activate()
            Keys.onSpacePressed: bubble.activate()
            function activate() {
                if (modelData.id === "__more__") ring.moreRequested()
                else ring.chosen(modelData.id)
            }
            Column {
                anchors.centerIn: parent
                spacing: 3
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: bubble.modelData.icon
                    font.pixelSize: 19
                    color: ring.currentAction === bubble.modelData.id ? ring.theme.bgSidebar : ring.theme.textPrimary
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: bubble.modelData.label || ""
                    font.pixelSize: 10
                    font.bold: true
                    color: ring.currentAction === bubble.modelData.id ? ring.theme.bgSidebar : ring.theme.textPrimary
                }
            }
            MouseArea {
                id: bubbleMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: bubble.activate()
            }
        }
    }
}
