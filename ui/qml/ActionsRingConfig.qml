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
    property int selectedSlot: 0
    property string pendingRemoval: ""
    property int pendingRemovalIndex: -1
    property int pendingRemovalParent: -1
    readonly property var topActions: backend.ringTopActions
    readonly property var leafActions: backend.ringLeafActions
    readonly property var slots: backend.actionsRingSlots
    readonly property var selectedValue: slots && selectedSlot < slots.length ? slots[selectedSlot] : "none"
    readonly property var directions: [s["ring.top"] || "Top", s["ring.right"] || "Right",
                                       s["ring.bottom"] || "Bottom", s["ring.left"] || "Left"]
    onSlotsChanged: if (slots && selectedSlot >= slots.length) selectedSlot = Math.max(0, slots.length - 1)

    Component {
        id: ringActionComboDelegate
        ItemDelegate {
            width: ListView.view ? ListView.view.width : implicitWidth
            highlighted: ListView.isCurrentItem
            font { family: uiState.fontFamily; pixelSize: 12 }
            contentItem: Text {
                leftPadding: 12; rightPadding: 12
                text: modelData && modelData.id === "none" ? (s["ring.empty"] || "Empty") : (lm.strings, lm.trAction(modelData ? modelData.label : ""))
                font { family: uiState.fontFamily; pixelSize: 12 }
                color: highlighted ? actionsRingConfig.theme.accent : actionsRingConfig.theme.textPrimary
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            background: Rectangle { color: highlighted ? Qt.rgba(0, 0.83, 0.67, 0.1) : "transparent" }
        }
    }

    function actionIndexForId(actionId, topLevel) {
        var actions = topLevel ? topActions : leafActions
        if (typeof actionId === "string" && actionId.indexOf("custom:") === 0)
            actionId = "__custom__"
        for (var i = 0; i < actions.length; i++)
            if (actions[i].id === actionId) return i
        for (var j = 0; j < actions.length; j++)
            if (actions[j].id === "none") return j
        return 0
    }
    function isFolder(slot) {
        return slot && typeof slot === "object" && slot.type === "folder"
    }
    function labelFor(slot) {
        if (isFolder(slot)) return slot.label
        if (!slot || slot === "none") return s["ring.empty"] || "Empty"
        return (lm.strings, lm.trAction(backend.actionLabelFor(slot || "none")))
    }
    function directionFor(index, count) {
        if (count === 4) return directions[index]
        if (count === 8) return [directions[0], s["ring.top_right"] || "Top right", directions[1],
                                s["ring.bottom_right"] || "Bottom right", directions[2],
                                s["ring.bottom_left"] || "Bottom left", directions[3],
                                s["ring.top_left"] || "Top left"][index]
        return ""
    }
    function positionFor(index, count) {
        var direction = directionFor(index, count)
        return (s["ring.position"] || "Position") + " " + (index + 1) + (direction ? " · " + direction : "")
    }
    function previewLabelFor(slot) {
        // Shortcuts remain in the selector and tooltip, but not in the small bubbles.
        return labelFor(slot).replace(/\s*\([^)]*\)/g, "").trim()
    }
    function commitFolderName() {
        if (folderLoader.item) folderLoader.item.commitName()
    }
    function chooseSlot(index) {
        if (selectedSlot === index) return
        commitFolderName()
        selectedSlot = index
    }
    function rebuildSlots(slotIndex, newActionId) {
        var current = backend.actionsRingSlots
        var result = []
        for (var i = 0; i < current.length; i++) result.push(current[i])
        while (result.length < 4) result.push("none")
        result[slotIndex] = newActionId
        backend.setActionsRingSlots(result)
    }
    function rebuildChild(slotIndex, childIndex, actionId) {
        var folder = backend.actionsRingSlots[slotIndex]
        if (!isFolder(folder)) return
        var children = []
        for (var i = 0; i < folder.children.length; i++) children.push(folder.children[i] || "none")
        children[childIndex] = actionId
        rebuildSlots(slotIndex, {type: "folder", label: folder.label, children: children})
    }
    function renameFolder(slotIndex, label) {
        var folder = backend.actionsRingSlots[slotIndex]
        if (!isFolder(folder)) return
        rebuildSlots(slotIndex, {type: "folder", label: label, children: folder.children})
    }
    function addSlot() {
        if (slots.length >= 8) return
        commitFolderName()
        var next = []
        for (var i = 0; i < slots.length; i++) next.push(slots[i])
        next.push("none")
        backend.setActionsRingSlots(next)
        selectedSlot = next.length - 1
    }
    function addChild() {
        var folder = selectedValue
        if (!isFolder(folder) || folder.children.length >= 9) return
        commitFolderName()
        folder = backend.actionsRingSlots[selectedSlot]
        var children = []
        for (var i = 0; i < folder.children.length; i++) children.push(folder.children[i])
        children.push("none")
        rebuildSlots(selectedSlot, {type: "folder", label: folder.label, children: children})
    }
    function requestRemoval(kind, index) {
        commitFolderName()
        var slot = kind === "slot" ? backend.actionsRingSlots[index] : backend.actionsRingSlots[selectedSlot].children[index]
        pendingRemoval = kind
        pendingRemovalIndex = index
        pendingRemovalParent = selectedSlot
        if (slot && slot !== "none") removeDialog.open()
        else performRemoval()
    }
    function performRemoval() {
        if (pendingRemoval === "slot") {
            var current = backend.actionsRingSlots
            if (current.length <= 4) return
            var next = []
            for (var i = 0; i < current.length; i++) if (i !== pendingRemovalIndex) next.push(current[i])
            selectedSlot = Math.min(pendingRemovalIndex, next.length - 1)
            backend.setActionsRingSlots(next)
        } else if (pendingRemoval === "child") {
            var folder = backend.actionsRingSlots[pendingRemovalParent]
            if (!isFolder(folder) || folder.children.length <= 4) return
            var children = []
            for (var j = 0; j < folder.children.length; j++) if (j !== pendingRemovalIndex) children.push(folder.children[j])
            rebuildSlots(pendingRemovalParent, {type: "folder", label: folder.label, children: children})
        }
        pendingRemoval = ""
    }
    function selectAction(idx) {
        var aid = topActions[idx].id
        if (aid === "__custom__") {
            pendingCustomSlot = selectedSlot
            pendingCustomChild = -1
            ringKeyCaptureDialog.open("", "")
        } else if (aid === "__smart__") {
            smartActionDialog.edit("", selectedSlot, -1)
        } else if (aid === "__folder__") {
            if (!isFolder(selectedValue))
                rebuildSlots(selectedSlot, {type: "folder", label: s["ring.new_folder"] || "New folder",
                                             children: ["none", "none", "none", "none"]})
        } else {
            rebuildSlots(selectedSlot, aid)
        }
    }

    ScrollView {
        id: pageScroll
        anchors.fill: parent
        clip: true
        contentWidth: availableWidth
        Column {
            width: Math.min(pageScroll.availableWidth, 1140)
            x: Math.max(0, (pageScroll.availableWidth - width) / 2)
            spacing: 0
            Item {
                width: parent.width; height: 96
                Column {
                    anchors { left: parent.left; leftMargin: 36; verticalCenter: parent.verticalCenter }
                    spacing: 4
                    Text { text: s["ring.title"] || "Actions Ring"; color: theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 24; bold: true } }
                    Text { text: s["ring.subtitle_new"] || "Make your most-used actions easy to reach."; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 13 } }
                }
            }
            Rectangle { width: parent.width - 72; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: theme.border }
            Item { width: 1; height: 22 }

            // Scope is presented as a choice, with the relevant profile beside it.
            Column {
                width: parent.width - 72; anchors.horizontalCenter: parent.horizontalCenter; spacing: 9
                Text { text: s["ring.scope_heading"] || "Where does this menu apply?"; color: theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 16; bold: true } }
                Text { width: parent.width; wrapMode: Text.WordWrap; text: backend.actionsRingUseGlobal ? (s["ring.scope_global_desc"] || "All apps share one set of actions.") : (s["ring.scope_perapp_desc"] || "Choose a profile to edit its actions."); color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 12 } }
                RowLayout {
                    width: parent.width; spacing: 6
                    SettingsTab {
                        objectName: "ringScopeGlobal"
                        label: s["ring.scope_all"] || "All apps"; icon: "circle"; selected: backend.actionsRingUseGlobal
                        onActivated: { actionsRingConfig.commitFolderName(); if (!backend.actionsRingUseGlobal) backend.setActionsRingUseGlobal(true) }
                    }
                    SettingsTab {
                        objectName: "ringScopePerApp"
                        label: s["ring.scope_each"] || "By app"; icon: "mouse-simple"; selected: !backend.actionsRingUseGlobal
                        onActivated: { actionsRingConfig.commitFolderName(); if (backend.actionsRingUseGlobal) backend.setActionsRingUseGlobal(false) }
                    }
                    PulseComboBox {
                        id: ringProfileCombo
                        objectName: "ringProfileCombo"
                        visible: !backend.actionsRingUseGlobal
                        Layout.preferredWidth: 230
                        model: backend.profiles; textRole: "label"
                        currentIndex: {
                            var profileName = backend.ringEditProfile || backend.activeProfile
                            for (var i = 0; i < backend.profiles.length; i++)
                                if (backend.profiles[i].name === profileName) return i
                            return 0
                        }
                        onActivated: function(idx) { actionsRingConfig.commitFolderName(); backend.setRingEditProfile(backend.profiles[idx].name) }
                    }
                    Item { Layout.fillWidth: true }
                }
            }
            Item { width: 1; height: 22 }

            Rectangle {
                width: parent.width - 72; anchors.horizontalCenter: parent.horizontalCenter
                height: editorContent.implicitHeight + 40
                radius: 20; color: theme.bgElevated; border.color: theme.border
                Column {
                    id: editorContent
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                    spacing: 16
                    RowLayout {
                        width: parent.width
                        Text { text: s["ring.slots_title"] || "Ring actions"; color: theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 17; bold: true } }
                        Text { text: actionsRingConfig.slots.length + " / 8"; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 11 } }
                        Item { Layout.fillWidth: true }
                        PulseButton {
                            objectName: "ringRemovePosition"
                            text: s["ring.remove_position"] || "Remove selected"
                            enabled: actionsRingConfig.slots.length > 4
                            onClicked: actionsRingConfig.requestRemoval("slot", actionsRingConfig.selectedSlot)
                        }
                        PulseButton {
                            objectName: "ringAddPosition"
                            primary: true
                            text: "+ " + (s["ring.add_position"] || "Add bubble")
                            enabled: actionsRingConfig.slots.length < 8
                            onClicked: actionsRingConfig.addSlot()
                        }
                    }
                    Text { width: parent.width; wrapMode: Text.WordWrap; text: s["ring.visual_help"] || "Select a position in the preview to choose its action. Folders open another ring."; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 12 } }
                    RowLayout {
                        width: parent.width; spacing: 22
                        Item {
                            id: ringPreview
                            Layout.preferredWidth: 300; Layout.preferredHeight: 300
                            Layout.alignment: Qt.AlignTop
                            Rectangle {
                                width: 250; height: 250; radius: width / 2
                                anchors.centerIn: parent; color: "transparent"; border.color: theme.border
                            }
                            Rectangle {
                                width: 48; height: 48; radius: 24; anchors.centerIn: parent
                                color: theme.bgCard; border.color: theme.border
                                Text { anchors.centerIn: parent; text: "✕"; color: theme.textDim; font.pixelSize: 16 }
                            }
                            Repeater {
                                model: actionsRingConfig.slots.length
                                Rectangle {
                                    id: dot
                                    required property int index
                                    objectName: "ringPosition_" + index
                                    readonly property real angle: index * 2 * Math.PI / Math.max(1, actionsRingConfig.slots.length)
                                    width: 68; height: 68; radius: 34
                                    x: ringPreview.width / 2 + 100 * Math.sin(angle) - width / 2
                                    y: ringPreview.height / 2 - 100 * Math.cos(angle) - height / 2
                                    color: actionsRingConfig.selectedSlot === index ? theme.accentDim : theme.bgCard
                                    border.width: actionsRingConfig.selectedSlot === index || activeFocus ? 2 : 1
                                    border.color: actionsRingConfig.selectedSlot === index || activeFocus ? theme.accent : theme.border
                                    activeFocusOnTab: true
                                    Accessible.role: Accessible.Button
                                    Accessible.name: actionsRingConfig.positionFor(index, actionsRingConfig.slots.length) + " · " + actionsRingConfig.labelFor(actionsRingConfig.slots[index])
                                    Accessible.onPressAction: actionsRingConfig.chooseSlot(index)
                                    ToolTip.visible: previewHover.containsMouse
                                    ToolTip.delay: 500
                                    ToolTip.text: actionsRingConfig.labelFor(actionsRingConfig.slots[index])
                                    Keys.onReturnPressed: actionsRingConfig.chooseSlot(index)
                                    Keys.onSpacePressed: actionsRingConfig.chooseSlot(index)
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Column {
                                        anchors.centerIn: parent; spacing: 2
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: index + 1; color: actionsRingConfig.selectedSlot === index ? theme.accent : theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 13; bold: true } }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: dot.width - 12; height: 28
                                            text: actionsRingConfig.previewLabelFor(actionsRingConfig.slots[index])
                                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                            wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                                            color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 10 }
                                        }
                                    }
                                    MouseArea { id: previewHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: actionsRingConfig.chooseSlot(index) }
                                }
                            }
                        }
                        Column {
                            Layout.fillWidth: true; Layout.alignment: Qt.AlignTop
                            spacing: 10
                            Row {
                                spacing: 8
                                Rectangle {
                                    width: 30; height: 30; radius: 10; color: theme.accentDim
                                    Text { anchors.centerIn: parent; text: actionsRingConfig.selectedSlot + 1; color: theme.accent; font { family: uiState.fontFamily; pixelSize: 13; bold: true } }
                                }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                    Text { text: actionsRingConfig.positionFor(actionsRingConfig.selectedSlot, actionsRingConfig.slots.length); color: theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 14; bold: true } }
                                    Text { text: s["ring.choose_action"] || "Choose what happens here"; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 11 } }
                                }
                            }
                            PulseComboBox {
                                id: topActionCombo
                                objectName: "ringTopActionCombo"
                                width: parent.width
                                model: actionsRingConfig.topActions; textRole: "label"; delegate: ringActionComboDelegate
                                currentIndex: actionsRingConfig.actionIndexForId(actionsRingConfig.isFolder(actionsRingConfig.selectedValue) ? "__folder__" : actionsRingConfig.selectedValue, true)
                                displayText: actionsRingConfig.isFolder(actionsRingConfig.selectedValue) ? (s["ring.folder_prefix"] || "Folder: ") + actionsRingConfig.selectedValue.label : actionsRingConfig.labelFor(actionsRingConfig.selectedValue)
                                onActivated: function(idx) { actionsRingConfig.selectAction(idx) }
                            }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                visible: typeof actionsRingConfig.selectedValue === "string"
                                         && (actionsRingConfig.selectedValue.indexOf("teams_") === 0
                                             || actionsRingConfig.selectedValue.indexOf("excel_") === 0
                                             || actionsRingConfig.selectedValue.indexOf("outlook_") === 0
                                             || actionsRingConfig.selectedValue.indexOf("zoom_") === 0
                                             || actionsRingConfig.selectedValue === "browser_reopen_tab")
                                text: s["ring.app_shortcut_hint"] || "This shortcut acts in the corresponding app when it is in focus."
                                color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 11 }
                            }
                            PulseButton {
                                visible: typeof actionsRingConfig.selectedValue === "string" && actionsRingConfig.selectedValue.indexOf("smart:") === 0
                                text: s["smart.edit"] || "Edit sequence"
                                onClicked: smartActionDialog.edit(actionsRingConfig.selectedValue, actionsRingConfig.selectedSlot, -1)
                            }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                visible: !actionsRingConfig.isFolder(actionsRingConfig.selectedValue)
                                text: s["ring.folder_hint"] || "Need more choices? Select ‘Action folder’ to add another ring."
                                color: theme.textDim; font { family: uiState.fontFamily; pixelSize: 11 }
                            }
                            Loader {
                                id: folderLoader
                                width: parent.width
                                active: actionsRingConfig.isFolder(actionsRingConfig.selectedValue)
                                sourceComponent: Column {
                                    id: folderEditor
                                    objectName: "pulseRingFolderEditor"
                                    property int editedSlot: -1
                                    property string editedName: ""
                                    function commitName() {
                                        if (editedSlot >= 0) {
                                            var slot = editedSlot
                                            editedSlot = -1
                                            actionsRingConfig.renameFolder(slot, editedName)
                                        }
                                    }
                                    spacing: 8
                                    Text { text: s["ring.folder_name"] || "Folder name"; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 11; bold: true } }
                                    TextField {
                                        objectName: "ringFolderName"
                                        width: parent.width; height: 42
                                        text: actionsRingConfig.isFolder(actionsRingConfig.selectedValue) ? actionsRingConfig.selectedValue.label : ""
                                        color: theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 12 }
                                        maximumLength: 40
                                        background: Rectangle { radius: 12; color: theme.bgInput; border.color: parent.activeFocus ? theme.accent : theme.border }
                                        onTextEdited: { folderEditor.editedSlot = actionsRingConfig.selectedSlot; folderEditor.editedName = text }
                                        onEditingFinished: folderEditor.commitName()
                                    }
                                    Text { width: parent.width; wrapMode: Text.WordWrap; text: (s["ring.folder_contents_many"] || "Choose up to nine actions inside this folder.") + "  " + (actionsRingConfig.isFolder(actionsRingConfig.selectedValue) ? actionsRingConfig.selectedValue.children.length : 0) + " / 9"; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 11 } }
                                    Repeater {
                                        model: actionsRingConfig.isFolder(actionsRingConfig.selectedValue) ? actionsRingConfig.selectedValue.children.length : 0
                                        RowLayout {
                                            id: childRow
                                            required property int index
                                            width: folderEditor.width; spacing: 8
                                            Text { Layout.preferredWidth: 65; text: actionsRingConfig.directionFor(childRow.index, actionsRingConfig.isFolder(actionsRingConfig.selectedValue) ? actionsRingConfig.selectedValue.children.length : 0) || "#" + (childRow.index + 1); elide: Text.ElideRight; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 11 } }
                                            PulseComboBox {
                                                Layout.fillWidth: true
                                                model: actionsRingConfig.leafActions; textRole: "label"; delegate: ringActionComboDelegate
                                                readonly property string actionId: actionsRingConfig.isFolder(actionsRingConfig.selectedValue) ? (actionsRingConfig.selectedValue.children[childRow.index] || "none") : "none"
                                                currentIndex: actionsRingConfig.actionIndexForId(actionId, false)
                                                displayText: actionsRingConfig.labelFor(actionId)
                                                onActivated: function(idx) {
                                                    var aid = actionsRingConfig.leafActions[idx].id
                                                    if (aid === "__custom__") {
                                                        actionsRingConfig.pendingCustomSlot = actionsRingConfig.selectedSlot
                                                        actionsRingConfig.pendingCustomChild = childRow.index
                                                        ringKeyCaptureDialog.open("", "")
                                                    } else if (aid === "__smart__") {
                                                        smartActionDialog.edit("", actionsRingConfig.selectedSlot, childRow.index)
                                                    } else actionsRingConfig.rebuildChild(actionsRingConfig.selectedSlot, childRow.index, aid)
                                                }
                                            }
                                            ToolButton {
                                                visible: actionsRingConfig.isFolder(actionsRingConfig.selectedValue)
                                                         && typeof actionsRingConfig.selectedValue.children[childRow.index] === "string"
                                                         && actionsRingConfig.selectedValue.children[childRow.index].indexOf("smart:") === 0
                                                text: "✎"
                                                Accessible.name: s["smart.edit"] || "Edit sequence"
                                                onClicked: smartActionDialog.edit(actionsRingConfig.selectedValue.children[childRow.index], actionsRingConfig.selectedSlot, childRow.index)
                                            }
                                            ToolButton {
                                                objectName: "ringRemoveChild_" + childRow.index
                                                visible: actionsRingConfig.isFolder(actionsRingConfig.selectedValue) && actionsRingConfig.selectedValue.children.length > 4
                                                text: "−"
                                                Accessible.name: (s["ring.remove_position"] || "Remove selected") + " " + (childRow.index + 1)
                                                onClicked: actionsRingConfig.requestRemoval("child", childRow.index)
                                            }
                                        }
                                    }
                                    PulseButton {
                                        objectName: "ringAddChild"
                                        text: "+ " + (s["ring.add_folder_action"] || "Add to folder")
                                        enabled: actionsRingConfig.isFolder(actionsRingConfig.selectedValue) && actionsRingConfig.selectedValue.children.length < 9
                                        onClicked: actionsRingConfig.addChild()
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Item { width: 1; height: 20 }
            Column {
                width: parent.width - 72; anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
                Text { text: s["ring.size_title"] || "Menu size"; color: theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 16; bold: true } }
                Text { width: parent.width; wrapMode: Text.WordWrap; text: s["ring.size_help"] || "Choose the size of the floating menu on screen."; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 12 } }
                Row {
                    spacing: 6
                    Repeater {
                        model: [{key:"small", label:s["ring.size_small"] || "Small"},
                                {key:"medium", label:s["ring.size_medium"] || "Medium"},
                                {key:"large", label:s["ring.size_large"] || "Large"}]
                        SettingsTab {
                            required property var modelData
                            label: modelData.label; icon: "circle"; selected: backend.actionsRingSize === modelData.key
                            onActivated: backend.setActionsRingSize(modelData.key)
                        }
                    }
                }
            }
            Item { width: 1; height: 20 }
            Column {
                width: parent.width - 72; anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
                RowLayout {
                    width: parent.width
                    Column {
                        Layout.fillWidth: true; spacing: 4
                        Text { text: s["ring.hold_delay"] || "Hold delay"; color: theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 16; bold: true } }
                        Text { width: parent.width; wrapMode: Text.WordWrap; text: s["ring.hold_help"] || "How long to hold the assigned button before the menu opens."; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 12 } }
                    }
                    Rectangle { Layout.preferredWidth: 82; Layout.preferredHeight: 36; radius: 12; color: theme.accentDim; Text { anchors.centerIn: parent; text: Math.round(holdDelaySlider.value) + " ms"; color: theme.accent; font { family: uiState.fontFamily; pixelSize: 13; bold: true } } }
                }
                RowLayout {
                    width: parent.width; spacing: 10
                    Text { text: s["ring.faster"] || "Faster"; color: theme.textDim; font { family: uiState.fontFamily; pixelSize: 11 } }
                    WheelSafeSlider {
                        id: holdDelaySlider; Layout.fillWidth: true
                        from: 100; to: 500; stepSize: 10; value: backend.actionsRingHoldMs
                        accentColor: theme.accent; accentDimColor: theme.accentDim; trackColor: theme.border
                        onMoved: holdDelaySave.restart()
                        onPressedChanged: if (!pressed && holdDelaySave.running) { holdDelaySave.stop(); backend.setActionsRingHoldMs(Math.round(value)) }
                    }
                    Text { text: s["ring.slower"] || "Slower"; color: theme.textDim; font { family: uiState.fontFamily; pixelSize: 11 } }
                    Timer { id: holdDelaySave; interval: 250; onTriggered: backend.setActionsRingHoldMs(Math.round(holdDelaySlider.value)) }
                }
            }
            Item { width: 1; height: 108 }
        }
    }
    SmartActionDialog {
        id: smartActionDialog
        onActionSaved: function(actionId, slot, child) {
            if (child >= 0) actionsRingConfig.rebuildChild(slot, child, actionId)
            else actionsRingConfig.rebuildSlots(slot, actionId)
        }
    }
    Dialog {
        id: removeDialog
        objectName: "ringRemoveConfirm"
        parent: Overlay.overlay
        modal: true; focus: true
        anchors.centerIn: parent
        width: Math.min(440, parent.width - 32)
        title: s["ring.remove_confirm_title"] || "Remove this bubble?"
        contentItem: Text {
            text: s["ring.remove_confirm_desc"] || "Its action or folder will be removed from this menu."
            color: theme.textPrimary; wrapMode: Text.WordWrap
            font { family: uiState.fontFamily; pixelSize: 13 }
        }
        footer: DialogButtonBox {
            PulseButton { text: s["mouse.cancel"] || "Cancel"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
            PulseButton { primary: true; text: s["ring.remove"] || "Remove"; DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole }
        }
        onAccepted: actionsRingConfig.performRemoval()
        onRejected: actionsRingConfig.pendingRemoval = ""
    }
    KeyCaptureDialog {
        id: ringKeyCaptureDialog
        onCaptured: function(comboString) {
            if (actionsRingConfig.pendingCustomSlot >= 0) {
                if (actionsRingConfig.pendingCustomChild >= 0)
                    actionsRingConfig.rebuildChild(actionsRingConfig.pendingCustomSlot, actionsRingConfig.pendingCustomChild, "custom:" + comboString)
                else actionsRingConfig.rebuildSlots(actionsRingConfig.pendingCustomSlot, "custom:" + comboString)
                actionsRingConfig.pendingCustomSlot = -1
                actionsRingConfig.pendingCustomChild = -1
            }
        }
        onCancelled: { actionsRingConfig.pendingCustomSlot = -1; actionsRingConfig.pendingCustomChild = -1 }
    }
}
