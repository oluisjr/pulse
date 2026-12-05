import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "Theme.js" as Theme

Dialog {
    id: dialog
    objectName: "pulseSmartActionDialog"
    parent: Overlay.overlay
    modal: true
    focus: true
    anchors.centerIn: parent
    width: Math.min(690, parent.width - 40)
    height: Math.min(parent.height - 40, Math.min(680, Math.max(460, 340 + steps.length * 120)))
    padding: 20
    title: ""
    readonly property var theme: Theme.palette(uiState.darkMode)
    property var s: lm.strings
    property string actionId: ""
    property int targetSlot: -1
    property int targetChild: -1
    property var steps: []
    property string errorText: ""
    readonly property var stepTypes: [
        {id:"action", label:s["smart.type_action"] || "Action"},
        {id:"shortcut", label:s["smart.type_shortcut"] || "Keyboard shortcut"},
        {id:"delay", label:s["smart.type_delay"] || "Wait"},
        {id:"url", label:s["smart.type_url"] || "Open website"},
        {id:"app", label:s["smart.type_app"] || "Open app"},
        {id:"text", label:s["smart.type_text"] || "Type text (Windows)"}
    ]
    readonly property var availableActions: {
        var all = backend.allActions, result = []
        for (var i = 0; i < all.length; i++)
            if (all[i].id !== "none" && all[i].id !== "activate_actions_ring" && all[i].id !== "__custom__") result.push(all[i])
        return result
    }
    signal actionSaved(string id, int slot, int child)

    function typeIndex(kind) {
        for (var i = 0; i < stepTypes.length; i++) if (stepTypes[i].id === kind) return i
        return 0
    }
    function actionIndex(id) {
        for (var i = 0; i < availableActions.length; i++) if (availableActions[i].id === id) return i
        return 0
    }
    function edit(id, slot, child) {
        actionId = id || ""; targetSlot = slot; targetChild = child; errorText = ""
        var info = actionId ? backend.smartActionInfo(actionId) : null
        nameField.text = info && info.name ? info.name : ""
        var incoming = info && info.steps ? info.steps : [{type:"action", value:"copy"}]
        var result = []
        for (var i = 0; i < incoming.length; i++) {
            var step = incoming[i]
            if (step.type === "action" && String(step.value).indexOf("custom:") === 0)
                result.push({type:"shortcut", value:String(step.value).substring(7)})
            else result.push({type:step.type, value:step.value})
        }
        steps = result
        open()
        nameField.forceActiveFocus()
    }
    function updateValue(index, value) {
        if (index >= 0 && index < steps.length) steps[index].value = value
    }
    function updateType(index, kind) {
        var next = steps.slice()
        var defaults = {action:"copy", shortcut:"", delay:500, url:"https://", app:"", text:""}
        next[index] = {type:kind, value:defaults[kind]}
        steps = next
    }
    function addStep() {
        if (steps.length >= 16) return
        var next = steps.slice(); next.push({type:"action", value:"copy"}); steps = next
    }
    function removeStep(index) {
        var next = steps.slice(); next.splice(index, 1); steps = next
    }
    function moveStep(index, offset) {
        var other = index + offset
        if (other < 0 || other >= steps.length) return
        var next = steps.slice(), item = next[index]
        next[index] = next[other]; next[other] = item; steps = next
    }
    function save() {
        var cleaned = []
        for (var i = 0; i < steps.length; i++) {
            var step = steps[i]
            cleaned.push(step.type === "shortcut" ? {type:"action", value:"custom:" + step.value} : {type:step.type, value:step.value})
        }
        var result = backend.saveSmartAction(actionId, nameField.text, cleaned)
        if (!result.ok) { errorText = result.error; return }
        actionSaved(result.id, targetSlot, targetChild)
        close()
    }

    Overlay.modal: Rectangle { color: "#a008101c" }
    background: Rectangle { radius: 22; color: theme.bgElevated; border.color: theme.border }
    header: Column {
        leftPadding: 22; rightPadding: 22; topPadding: 20; bottomPadding: 8; spacing: 4
        Text { text: s["smart.title"] || "Smart action"; color: theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 20; bold: true } }
        Text { width: dialog.width - 44; text: s["smart.desc"] || "Run a sequence of steps from one bubble."; wrapMode: Text.WordWrap; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 12 } }
    }
    contentItem: ColumnLayout {
        spacing: 10
        Text { text: s["smart.name"] || "Name"; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 11; bold: true } }
        Text { text: s["smart.name_hint"] || "For example: Start work"; color: theme.textDim; font { family: uiState.fontFamily; pixelSize: 11 } }
        TextField {
            id: nameField
            objectName: "smartActionName"
            Layout.fillWidth: true
            maximumLength: 48
            color: theme.textPrimary
            background: Rectangle { radius: 11; color: theme.bgInput; border.color: nameField.activeFocus ? theme.accent : theme.border }
        }
        RowLayout {
            Layout.fillWidth: true
            Text { text: s["smart.steps"] || "Steps"; color: theme.textPrimary; font { family: uiState.fontFamily; pixelSize: 14; bold: true } }
            Text { text: dialog.steps.length + " / 16"; color: theme.textDim; font { family: uiState.fontFamily; pixelSize: 11 } }
            Item { Layout.fillWidth: true }
            PulseButton { objectName: "smartAddStep"; text: "+ " + (s["smart.add_step"] || "Add step"); enabled: dialog.steps.length < 16; onClicked: dialog.addStep() }
        }
        ScrollView {
            id: stepScroll
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            Column {
                width: stepScroll.availableWidth
                spacing: 8
                Repeater {
                    model: dialog.steps
                    Rectangle {
                        id: stepRow
                        required property int index
                        required property var modelData
                        width: stepScroll.availableWidth
                        height: stepContent.implicitHeight + 20
                        radius: 14; color: theme.bgCard; border.color: theme.border
                        ColumnLayout {
                            id: stepContent
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                            spacing: 6
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Rectangle {
                                    Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 9; color: theme.accentDim
                                    Text { anchors.centerIn: parent; text: stepRow.index + 1; color: theme.accent; font { family: uiState.fontFamily; pixelSize: 11; bold: true } }
                                }
                                PulseComboBox {
                                    Layout.fillWidth: true
                                    model: dialog.stepTypes; textRole: "label"
                                    currentIndex: dialog.typeIndex(stepRow.modelData.type)
                                    onActivated: function(idx) { dialog.updateType(stepRow.index, dialog.stepTypes[idx].id) }
                                }
                                ToolButton { text:"↑"; enabled:stepRow.index > 0; Accessible.name:s["smart.up"] || "Move up"; onClicked:dialog.moveStep(stepRow.index, -1) }
                                ToolButton { text:"↓"; enabled:stepRow.index < dialog.steps.length - 1; Accessible.name:s["smart.down"] || "Move down"; onClicked:dialog.moveStep(stepRow.index, 1) }
                                ToolButton { text:"✕"; Accessible.name:s["smart.remove"] || "Remove step"; onClicked:dialog.removeStep(stepRow.index) }
                            }
                            Loader {
                                id: stepLoader
                                Layout.fillWidth: true
                                sourceComponent: stepRow.modelData.type === "action" ? actionInput
                                    : stepRow.modelData.type === "delay" ? delayInput
                                    : stepRow.modelData.type === "app" ? appInput
                                    : stepRow.modelData.type === "text" ? textInput : lineInput
                            }
                            Component {
                                id: actionInput
                                PulseComboBox {
                                    model: dialog.availableActions; textRole: "label"
                                    currentIndex: dialog.actionIndex(stepRow.modelData.value)
                                    displayText: (lm.strings, lm.trAction(currentText))
                                    delegate: ItemDelegate {
                                        width: ListView.view ? ListView.view.width : implicitWidth
                                        text: (lm.strings, lm.trAction(modelData ? modelData.label : ""))
                                        highlighted: ListView.isCurrentItem
                                    }
                                    onActivated: function(idx) { dialog.updateValue(stepRow.index, dialog.availableActions[idx].id) }
                                }
                            }
                            Component {
                                id: delayInput
                                RowLayout {
                                    Text { text: s["smart.wait_for"] || "Wait"; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 12 } }
                                    SpinBox {
                                        from: 100; to: 10000; stepSize: 100; editable: true
                                        value: Number(stepRow.modelData.value) || 500
                                        textFromValue: function(value) { return value + " ms" }
                                        valueFromText: function(text) { return parseInt(text) || 100 }
                                        onValueModified: dialog.updateValue(stepRow.index, value)
                                    }
                                    Item { Layout.fillWidth: true }
                                }
                            }
                            Component {
                                id: lineInput
                                TextField {
                                    text: stepRow.modelData.value || ""
                                    placeholderText: stepRow.modelData.type === "shortcut" ? (s["smart.shortcut_hint"] || "e.g. ctrl+shift+a") : "https://…"
                                    color: theme.textPrimary
                                    background: Rectangle { radius: 10; color: theme.bgInput; border.color: parent.activeFocus ? theme.accent : theme.border }
                                    onTextEdited: dialog.updateValue(stepRow.index, text)
                                }
                            }
                            Component {
                                id: appInput
                                RowLayout {
                                    TextField {
                                        id: appPath
                                        Layout.fillWidth: true; text: stepRow.modelData.value || ""
                                        placeholderText: s["smart.app_hint"] || "Choose an application file"
                                        color: theme.textPrimary
                                        background: Rectangle { radius: 10; color: theme.bgInput; border.color: parent.activeFocus ? theme.accent : theme.border }
                                        onTextEdited: dialog.updateValue(stepRow.index, text)
                                    }
                                    PulseButton {
                                        text: s["mouse.browse"] || "Browse"
                                        onClicked: { var path = backend.chooseSmartApp(); if (path) { appPath.text = path; dialog.updateValue(stepRow.index, path) } }
                                    }
                                }
                            }
                            Component {
                                id: textInput
                                TextArea {
                                    implicitHeight: 72
                                    text: stepRow.modelData.value || ""
                                    placeholderText: s["smart.text_hint"] || "Text to type in the active app"
                                    wrapMode: TextEdit.Wrap
                                    color: theme.textPrimary
                                    background: Rectangle { radius: 10; color: theme.bgInput; border.color: parent.activeFocus ? theme.accent : theme.border }
                                    onTextEdited: dialog.updateValue(stepRow.index, text)
                                }
                            }
                        }
                    }
                }
            }
        }
        Text { Layout.fillWidth: true; text: dialog.errorText; visible: !!dialog.errorText; wrapMode: Text.WordWrap; color: theme.danger; font { family: uiState.fontFamily; pixelSize: 12 } }
        Text { Layout.fillWidth: true; text: s["smart.shared_hint"] || "Saved actions can be reused by any profile. Editing one updates all its uses."; wrapMode: Text.WordWrap; color: theme.textSecondary; font { family: uiState.fontFamily; pixelSize: 11 } }
    }
    footer: DialogButtonBox {
        PulseButton { visible: !!dialog.actionId; text: s["smart.delete"] || "Delete action"; DialogButtonBox.buttonRole: DialogButtonBox.ActionRole; onClicked: deleteConfirm.open() }
        PulseButton { text: s["mouse.cancel"] || "Cancel"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
        PulseButton { objectName: "smartSave"; primary: true; text: s["smart.save"] || "Save action"; DialogButtonBox.buttonRole: DialogButtonBox.ActionRole; onClicked: dialog.save() }
    }
    Dialog {
        id: deleteConfirm
        parent: Overlay.overlay
        modal: true
        anchors.centerIn: parent
        title: s["smart.delete_title"] || "Delete this action?"
        width: Math.min(440, parent.width - 32)
        contentItem: Text {
            text: s["smart.delete_desc"] || "It will be removed from every bubble and profile where it is used."
            color: dialog.theme.textPrimary; wrapMode: Text.WordWrap
            font { family: uiState.fontFamily; pixelSize: 13 }
        }
        footer: DialogButtonBox {
            PulseButton { text: s["mouse.cancel"] || "Cancel"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
            PulseButton { primary: true; text: s["smart.delete"] || "Delete action"; DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole }
        }
        onAccepted: if (backend.deleteSmartAction(dialog.actionId)) dialog.close()
    }
}
