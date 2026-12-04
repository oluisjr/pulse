import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "Theme.js" as Theme

Item {
    id: actionsRingConfig
    objectName: "pulseRingSettings"
    readonly property var theme: Theme.palette(uiState.darkMode)
    property var s: lm.strings
    property int pendingCustomSlot: -1
    property int pendingCustomChild: -1
    readonly property var topActions: backend.ringTopActions
    readonly property var leafActions: backend.ringLeafActions

    Component {
        id: ringActionComboDelegate
        ItemDelegate {
            width: parent ? parent.width : implicitWidth
            highlighted: ListView.isCurrentItem
            font { family: uiState.fontFamily; pixelSize: 11 }
            contentItem: Text {
                leftPadding: 10; rightPadding: 10
                text: (lm.strings, lm.trAction(modelData ? modelData.label : ""))
                font { family: uiState.fontFamily; pixelSize: 11 }
                color: highlighted ? actionsRingConfig.theme.accent
                                   : actionsRingConfig.theme.textPrimary
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                color: highlighted ? Qt.rgba(0, 0.83, 0.67, 0.1) : "transparent"
            }
        }
    }

    function actionIndexForId(actionId, topLevel) {
        var actions = topLevel ? topActions : leafActions
        for (var i = 0; i < actions.length; i++)
            if (actions[i].id === actionId) return i
        return 0
    }

    function rebuildSlots(slotIndex, newActionId) {
        var current = backend.actionsRingSlots
        var slots = []
        for (var i = 0; i < current.length; i++)
            slots.push(current[i])
        while (slots.length < 4)
            slots.push("none")
        slots[slotIndex] = newActionId
        backend.setActionsRingSlots(slots)
    }

    function isFolder(slot) {
        return slot && typeof slot === "object" && slot.type === "folder"
    }

    function rebuildChild(slotIndex, childIndex, actionId) {
        var slots = backend.actionsRingSlots
        var folder = slots[slotIndex]
        if (!isFolder(folder)) return
        var children = []
        for (var i = 0; i < 4; i++) children.push(folder.children[i] || "none")
        children[childIndex] = actionId
        rebuildSlots(slotIndex, {type: "folder", label: folder.label, children: children})
    }

    function renameFolder(slotIndex, label) {
        var folder = backend.actionsRingSlots[slotIndex]
        if (!isFolder(folder)) return
        rebuildSlots(slotIndex, {type: "folder", label: label, children: folder.children})
    }

    ScrollView {
        id: pageScroll
        anchors.fill: parent
        clip: true
        contentWidth: availableWidth

        Column {
            id: mainCol
            width: pageScroll.availableWidth
            spacing: 0

            // ── Header ──────────────────────────────────────────────
            Item {
                width: parent.width
                height: 96

                Column {
                    anchors {
                        left: parent.left
                        leftMargin: 36
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 4

                    Text {
                        text: s["ring.title"] || "Actions Ring"
                        font {
                            family: uiState.fontFamily
                            pixelSize: 24
                            bold: true
                        }
                        color: actionsRingConfig.theme.textPrimary
                    }

                    Text {
                        text: s["ring.subtitle"]
                              || "Configure hold delay and sector actions for the radial menu"
                        font {
                            family: uiState.fontFamily
                            pixelSize: 13
                        }
                        color: actionsRingConfig.theme.textSecondary
                    }
                }
            }

            Rectangle {
                width: parent.width - 72
                height: 1
                color: actionsRingConfig.theme.border
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Item { width: 1; height: 20 }

            // ── Hold Delay Slider Card ───────────────────────────────
            Rectangle {
                width: parent.width - 72
                anchors.horizontalCenter: parent.horizontalCenter
                height: holdDelayContent.implicitHeight + 40
                radius: Theme.radius
                color: actionsRingConfig.theme.bgCard
                border.width: 1
                border.color: actionsRingConfig.theme.border

                Column {
                    id: holdDelayContent
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: 20
                    }
                    spacing: 12

                    Row {
                        width: parent.width
                        spacing: 8

                        Text {
                            text: s["ring.hold_delay"] || "Hold Delay"
                            font {
                                family: uiState.fontFamily
                                pixelSize: 16
                                bold: true
                            }
                            color: actionsRingConfig.theme.textPrimary
                        }

                        Text {
                            text: (holdDelaySlider.pressed
                                   ? Math.round(holdDelaySlider.value)
                                   : backend.actionsRingHoldMs) + " ms"
                            font {
                                family: uiState.fontFamily
                                pixelSize: 14
                            }
                            color: actionsRingConfig.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        text: s["ring.hold_delay_desc"]
                              || "How long to hold the thumb button before the ring appears"
                        font {
                            family: uiState.fontFamily
                            pixelSize: 12
                        }
                        color: actionsRingConfig.theme.textSecondary
                        wrapMode: Text.WordWrap
                        width: parent.width
                    }

                    RowLayout {
                        width: parent.width
                        spacing: 12

                        Text {
                            text: "100"
                            font { family: uiState.fontFamily; pixelSize: 11 }
                            color: actionsRingConfig.theme.textDim
                        }

                        WheelSafeSlider {
                            id: holdDelaySlider
                            Layout.fillWidth: true
                            from: 100
                            to: 500
                            stepSize: 10
                            value: backend.actionsRingHoldMs
                            accentColor: actionsRingConfig.theme.accent
                            accentDimColor: actionsRingConfig.theme.accentDim
                            trackColor: actionsRingConfig.theme.border
                            onMoved: holdDelaySave.restart()
                            onPressedChanged: {
                                if (!pressed) {
                                    holdDelaySave.stop()
                                    backend.setActionsRingHoldMs(Math.round(value))
                                }
                            }
                        }

                        Text {
                            text: "500"
                            font { family: uiState.fontFamily; pixelSize: 11 }
                            color: actionsRingConfig.theme.textDim
                        }

                        Rectangle {
                            Layout.preferredWidth: 80
                            Layout.preferredHeight: 36
                            radius: 10
                            color: actionsRingConfig.theme.accentDim

                            Text {
                                id: holdDelayLabel
                                anchors.centerIn: parent
                                text: (holdDelaySlider.pressed
                                       ? Math.round(holdDelaySlider.value)
                                       : backend.actionsRingHoldMs) + " ms"
                                font {
                                    family: uiState.fontFamily
                                    pixelSize: 14
                                    bold: true
                                }
                                color: actionsRingConfig.theme.accent
                            }
                        }
                    }

                    Timer {
                        id: holdDelaySave
                        interval: 250
                        repeat: false
                        onTriggered: backend.setActionsRingHoldMs(
                            Math.round(holdDelaySlider.value))
                    }
                }
            }

            Item { width: 1; height: 16 }

            // ── Ring Scope Card (global vs per-app) ──────────────────
            Rectangle {
                width: parent.width - 72
                anchors.horizontalCenter: parent.horizontalCenter
                height: ringScopeContent.implicitHeight + 40
                radius: Theme.radius
                color: actionsRingConfig.theme.bgCard
                border.width: 1
                border.color: actionsRingConfig.theme.border

                Column {
                    id: ringScopeContent
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: 20
                    }
                    spacing: 12

                    Row {
                        width: parent.width

                        Text {
                            text: s["ring.scope_title"] || "Same ring for every app"
                            font { family: uiState.fontFamily; pixelSize: 16; bold: true }
                            color: actionsRingConfig.theme.textPrimary
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - ringScopeSwitch.width
                        }

                        Switch {
                            id: ringScopeSwitch
                            checked: backend.actionsRingUseGlobal
                            anchors.verticalCenter: parent.verticalCenter
                            onToggled: backend.setActionsRingUseGlobal(checked)
                        }
                    }

                    Text {
                        text: backend.actionsRingUseGlobal
                              ? (s["ring.scope_global_desc"]
                                 || "All apps share one set of ring actions.")
                              : (s["ring.scope_perapp_desc"]
                                 || "Each app has its own ring actions. Pick an app below to edit its ring.")
                        font { family: uiState.fontFamily; pixelSize: 12 }
                        color: actionsRingConfig.theme.textSecondary
                        wrapMode: Text.WordWrap
                        width: parent.width
                    }

                    // Profile picker (shown only in per-app mode)
                    Row {
                        width: parent.width
                        spacing: 10
                        visible: !backend.actionsRingUseGlobal

                        Text {
                            text: s["ring.scope_app"] || "App"
                            font { family: uiState.fontFamily; pixelSize: 12; bold: true }
                            color: actionsRingConfig.theme.textPrimary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        ComboBox {
                            id: ringProfileCombo
                            width: parent.width - 60
                            model: backend.profiles
                            textRole: "label"
                            Material.accent: actionsRingConfig.theme.accent
                            font { family: uiState.fontFamily; pixelSize: 11 }
                            currentIndex: {
                                var profs = backend.profiles
                                for (var i = 0; i < profs.length; i++)
                                    if (profs[i].name === backend.ringEditProfile)
                                        return i
                                return 0
                            }
                            onActivated: function(idx) {
                                backend.setRingEditProfile(backend.profiles[idx].name)
                            }
                        }
                    }
                }
            }

            Item { width: 1; height: 16 }

            // ── Ring Slot Editor Card ────────────────────────────────
            Rectangle {
                width: parent.width - 72
                anchors.horizontalCenter: parent.horizontalCenter
                height: slotsContent.implicitHeight + 40
                radius: Theme.radius
                color: actionsRingConfig.theme.bgCard
                border.width: 1
                border.color: actionsRingConfig.theme.border

                Column {
                    id: slotsContent
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: 20
                    }
                    spacing: 12

                    Text {
                        text: s["ring.slots_title"] || "Ring Actions"
                        font {
                            family: uiState.fontFamily
                            pixelSize: 16
                            bold: true
                        }
                        color: actionsRingConfig.theme.textPrimary
                    }

                    Text {
                        text: s["ring.slots_desc"]
                              || "Choose the actions available in each sector of the radial menu"
                        font {
                            family: uiState.fontFamily
                            pixelSize: 12
                        }
                        color: actionsRingConfig.theme.textSecondary
                        wrapMode: Text.WordWrap
                        width: parent.width
                    }

                    Repeater {
                        model: 4

                        delegate: Column {
                            id: outerSlot
                            objectName: "pulseRingOuterSlot"
                            required property int index
                            width: slotsContent.width
                            spacing: 8
                            readonly property var slotValue: {
                                var slots = backend.actionsRingSlots
                                return slots && index < slots.length ? slots[index] : "none"
                            }

                            RowLayout {
                                width: parent.width
                                spacing: 12
                                Text {
                                    text: (s["ring.slot_prefix"] || "Slot ") + (outerSlot.index + 1)
                                    Layout.preferredWidth: 60
                                    font { family: uiState.fontFamily; pixelSize: 12; bold: true }
                                    color: actionsRingConfig.theme.textPrimary
                                }
                                ComboBox {
                                    Layout.fillWidth: true
                                    model: actionsRingConfig.topActions
                                    textRole: "label"
                                    delegate: ringActionComboDelegate
                                    Material.accent: actionsRingConfig.theme.accent
                                    font { family: uiState.fontFamily; pixelSize: 11 }
                                    currentIndex: actionsRingConfig.actionIndexForId(
                                        actionsRingConfig.isFolder(outerSlot.slotValue) ? "__folder__" : outerSlot.slotValue, true)
                                    displayText: actionsRingConfig.isFolder(outerSlot.slotValue)
                                                 ? "Pasta: " + outerSlot.slotValue.label
                                                 : (lm.strings, lm.trAction(backend.actionLabelFor(outerSlot.slotValue)))
                                    onActivated: function(idx) {
                                        var aid = actionsRingConfig.topActions[idx].id
                                        if (aid === "__custom__") {
                                            actionsRingConfig.pendingCustomSlot = outerSlot.index
                                            actionsRingConfig.pendingCustomChild = -1
                                            ringKeyCaptureDialog.open("", "")
                                        } else if (aid === "__folder__") {
                                            if (!actionsRingConfig.isFolder(outerSlot.slotValue))
                                                actionsRingConfig.rebuildSlots(outerSlot.index,
                                                    {type: "folder", label: "Nova pasta", children: ["none", "none", "none", "none"]})
                                        } else {
                                            actionsRingConfig.rebuildSlots(outerSlot.index, aid)
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                objectName: "pulseRingFolderEditor"
                                width: parent.width
                                visible: actionsRingConfig.isFolder(outerSlot.slotValue)
                                height: visible ? folderLoader.implicitHeight + 24 : 0
                                radius: 14
                                color: actionsRingConfig.theme.bgSubtle
                                border.color: actionsRingConfig.theme.border
                                Loader {
                                    id: folderLoader
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                                    active: actionsRingConfig.isFolder(outerSlot.slotValue)
                                    sourceComponent: Column {
                                        id: folderEditor
                                        spacing: 6
                                        TextField {
                                            width: parent.width
                                            placeholderText: "Nome da pasta"
                                            text: actionsRingConfig.isFolder(outerSlot.slotValue) ? outerSlot.slotValue.label : ""
                                            maximumLength: 40
                                            onEditingFinished: actionsRingConfig.renameFolder(outerSlot.index, text)
                                        }
                                        Repeater {
                                            model: 4
                                            delegate: RowLayout {
                                                id: childRow
                                                required property int index
                                                width: folderEditor.width
                                                Text { text: "↳ " + (childRow.index + 1); color: actionsRingConfig.theme.textSecondary; Layout.preferredWidth: 45 }
                                                ComboBox {
                                                    Layout.fillWidth: true
                                                    model: actionsRingConfig.leafActions
                                                    textRole: "label"
                                                    delegate: ringActionComboDelegate
                                                    font { family: uiState.fontFamily; pixelSize: 11 }
                                                    readonly property string actionId: actionsRingConfig.isFolder(outerSlot.slotValue)
                                                        ? (outerSlot.slotValue.children[childRow.index] || "none") : "none"
                                                    currentIndex: actionsRingConfig.actionIndexForId(actionId, false)
                                                    displayText: (lm.strings, lm.trAction(backend.actionLabelFor(actionId)))
                                                    onActivated: function(idx) {
                                                        var aid = actionsRingConfig.leafActions[idx].id
                                                        if (aid === "__custom__") {
                                                            actionsRingConfig.pendingCustomSlot = outerSlot.index
                                                            actionsRingConfig.pendingCustomChild = childRow.index
                                                            ringKeyCaptureDialog.open("", "")
                                                        } else {
                                                            actionsRingConfig.rebuildChild(outerSlot.index, childRow.index, aid)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item { width: 1; height: 32 }
        }
    }

    // Key capture dialog for custom-shortcut ring slots
    KeyCaptureDialog {
        id: ringKeyCaptureDialog
        onCaptured: function(comboString) {
            if (actionsRingConfig.pendingCustomSlot >= 0) {
                if (actionsRingConfig.pendingCustomChild >= 0)
                    actionsRingConfig.rebuildChild(actionsRingConfig.pendingCustomSlot,
                        actionsRingConfig.pendingCustomChild, "custom:" + comboString)
                else
                    actionsRingConfig.rebuildSlots(actionsRingConfig.pendingCustomSlot, "custom:" + comboString)
                actionsRingConfig.pendingCustomSlot = -1
                actionsRingConfig.pendingCustomChild = -1
            }
        }
        onCancelled: { actionsRingConfig.pendingCustomSlot = -1; actionsRingConfig.pendingCustomChild = -1 }
    }
}
