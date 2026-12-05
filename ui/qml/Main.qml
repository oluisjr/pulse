import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Effects
import "Theme.js" as Theme

ApplicationWindow {
    id: root
    visible: !launchHidden
    width: 1500
    height: 800
    minimumWidth: 920
    minimumHeight: 620
    readonly property string versionLabel: "v" + appVersion
    title: "Pulse"

    property string appearanceMode: uiState.appearanceMode
    readonly property bool darkMode: appearanceMode === "dark"
                                    || (appearanceMode === "system"
                                        && uiState.systemDarkMode)
    readonly property var theme: Theme.palette(darkMode)
    readonly property string monoFontFamily: Qt.platform.os === "osx"
                                               ? "Menlo"
                                               : (Qt.platform.os === "windows"
                                                  ? "Consolas"
                                                  : "monospace")
    property var s: lm.strings
    property int currentPage: 0
    property Item hoveredNavItem: null
    property string hoveredNavText: ""
    property string hoveredNavTipKey: ""
    property real hoveredNavCenterX: 0
    property real hoveredNavCenterY: 0
    readonly property bool shortcutsBlocked: aboutDialog.visible
                                            || mousePageView.hasBlockingDialog

    property var navModel: {
        var items = [
            { icon: "mouse-simple", tipKey: "nav.mouse_profiles", page: 0 },
            { icon: "sliders-horizontal", tipKey: "nav.point_scroll", page: 1 }
        ]
        if (backend.hapticSupported) {
            items.push({ icon: "circle", tipKey: "nav.haptic_feedback", page: 2 })
        }
        // The ring itself runs on any device that has a button mapped to it
        // (see core/engine.py), so gate its config page on the mapping alone.
        if (backend.actionsRingActive) {
            items.push({ icon: "target", tipKey: "nav.actions_ring", page: 3 })
        }
        return items
    }

    function openPage(page) {
        if (root.currentPage === page)
            return
        root.currentPage = page
        root.contentItem.forceActiveFocus(Qt.OtherFocusReason)
    }

    color: theme.bg

    Material.theme: darkMode ? Material.Dark : Material.Light
    Material.accent: theme.accent
    Material.background: theme.bg
    Material.foreground: theme.textPrimary

    function openQuickControls() {
        quickWindow.show()
        quickWindow.raise()
        quickWindow.requestActivate()
    }

    QuickControls {
        id: quickWindow
        theme: root.theme
        onOpenFullSettings: {
            quickWindow.hide()
            root.show()
            root.raise()
            root.requestActivate()
            root.openPage(1)
        }
    }

    Item {
        anchors.fill: parent

        StackLayout {
            id: contentStack
            objectName: "pulseContentStack"
            anchors.fill: parent
            currentIndex: root.currentPage
            MousePage { id: mousePageView }
            Loader { active: root.currentPage === 1 || item; source: "ScrollPage.qml" }
            Loader { active: (root.currentPage === 2 || item) && backend.hapticSupported; source: "HapticPage.qml" }
            Loader { active: (root.currentPage === 3 || item) && backend.actionsRingActive; source: "ActionsRingConfig.qml" }
        }

        Item {
            id: dockLayer
            objectName: "pulseDockLayer"
            anchors.fill: parent
            // The software renderer cannot render shader effects. The same
            // floating translucent bar remains usable as a lightweight fallback.
            readonly property bool blurAvailable: GraphicsInfo.api !== GraphicsInfo.Software
                                                  && GraphicsInfo.api !== GraphicsInfo.Unknown
            Rectangle {
                id: dockSurface
                objectName: "pulseFloatingDock"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                width: Math.min(parent.width - 32, dockRow.implicitWidth + 28)
                height: 62
                radius: 24
                color: "transparent"

                Loader {
                    anchors.fill: parent
                    active: dockLayer.blurAvailable
                    sourceComponent: Item {
                        ShaderEffectSource {
                            id: dockBackdrop
                            sourceItem: contentStack
                            sourceRect: Qt.rect(dockSurface.x, dockSurface.y, dockSurface.width, dockSurface.height)
                            textureSize: Qt.size(Math.max(1, Math.round(width / 2)), Math.max(1, Math.round(height / 2)))
                            anchors.fill: parent
                            live: true
                            hideSource: false
                            visible: false
                        }
                        Rectangle {
                            id: dockMask
                            anchors.fill: parent
                            radius: dockSurface.radius
                            color: "white"
                            layer.enabled: true
                            visible: false
                        }
                        MultiEffect {
                            objectName: "pulseDockBlur"
                            anchors.fill: parent
                            source: dockBackdrop
                            blurEnabled: true
                            blurMax: 24
                            blur: 0.8
                            autoPaddingEnabled: false
                            maskEnabled: true
                            maskSource: dockMask
                            maskSpreadAtMin: 0.1
                        }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: root.darkMode
                           ? Qt.rgba(0.10, 0.16, 0.21, dockLayer.blurAvailable ? 0.48 : 0.78)
                           : Qt.rgba(0.91, 0.95, 0.98, dockLayer.blurAvailable ? 0.52 : 0.78)
                }
                border.width: 1
                border.color: root.darkMode ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.9)
                Rectangle {
                    anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
                    anchors.topMargin: 1; width: parent.width - 44; height: 1
                    color: Qt.rgba(1, 1, 1, root.darkMode ? 0.13 : 0.9)
                }
                Row {
                    id: dockRow
                    anchors.centerIn: parent
                    spacing: 4
                    Image { width: 36; height: 36; anchors.verticalCenter: parent.verticalCenter; source: "../../images/icons/pulse-mark.svg"; fillMode: Image.PreserveAspectFit }
                    Item { width: 8; height: 1 }
                    Repeater {
                        model: root.navModel
                        delegate: Rectangle {
                            id: dockItem
                            required property var modelData
                            width: dockText.implicitWidth + 54
                            height: 46; radius: 16
                            color: root.currentPage === modelData.page ? root.theme.accentDim : dockMouse.containsMouse ? Qt.rgba(1, 1, 1, root.darkMode ? 0.08 : 0.5) : "transparent"
                            Accessible.role: Accessible.Button
                            Accessible.name: lm.strings[modelData.tipKey] || modelData.tipKey
                            Accessible.onPressAction: root.openPage(modelData.page)
                            Row {
                                anchors.centerIn: parent; spacing: 8
                                AppIcon { width: 20; height: 20; name: dockItem.modelData.icon; iconColor: root.currentPage === dockItem.modelData.page ? root.theme.accent : root.theme.textSecondary }
                                Text {
                                    id: dockText
                                    text: lm.strings[dockItem.modelData.tipKey] || dockItem.modelData.tipKey
                                    color: root.currentPage === dockItem.modelData.page ? root.theme.accent : root.theme.textPrimary
                                    font { family: uiState.fontFamily; pixelSize: 12; bold: root.currentPage === dockItem.modelData.page }
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            MouseArea { id: dockMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openPage(dockItem.modelData.page) }
                        }
                    }
                    Rectangle { width: 1; height: 28; anchors.verticalCenter: parent.verticalCenter; color: root.theme.border }
                    ToolButton { text: "⚡"; Accessible.name: "Configurações rápidas"; ToolTip.text: "Configurações rápidas"; ToolTip.visible: hovered; onClicked: root.openQuickControls() }
                    ToolButton { text: "ⓘ"; Accessible.name: "Sobre o Pulse"; ToolTip.text: "Sobre o Pulse"; ToolTip.visible: hovered; onClicked: aboutDialog.open() }
                }
            }
        }
    }

    Dialog {
        id: aboutDialog
        parent: Overlay.overlay
        modal: true
        focus: true
        title: ""
        width: 500
        height: 500
        x: Math.round((parent.width - width) / 2)
        y: Math.round((parent.height - height) / 2)
        padding: 0

        background: Rectangle {
            radius: 24
            color: theme.bgElevated
            border.width: 1
            border.color: theme.border
        }

        contentItem: Item {
            width: aboutDialog.width
            height: aboutDialog.height

            Item {
                id: aboutHeader
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: 16
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                height: 44

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    Rectangle {
                        width: 36
                        height: 36
                        radius: 12
                        color: root.theme.accentDim

                        AppIcon {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            name: "info"
                            iconColor: root.theme.accent
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        Text {
                            text: lm.strings["about.title"] || "About Pulse"
                            font { family: uiState.fontFamily; pixelSize: 17; bold: true }
                            color: theme.textPrimary
                        }

                        Text {
                            text: lm.strings["about.subtitle"] || ""
                            font { family: uiState.fontFamily; pixelSize: 11 }
                            color: theme.textSecondary
                        }
                    }
                }

                Rectangle {
                    width: 34
                    height: 34
                    radius: 12
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    color: closeAboutMouse.containsMouse
                           ? Qt.rgba(1, 1, 1, uiState.darkMode ? 0.08 : 0.65)
                           : "transparent"

                    Accessible.role: Accessible.Button
                    Accessible.name: s["dialog.close"]
                    Accessible.onPressAction: aboutDialog.close()

                    AppIcon {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        name: "x"
                        iconColor: theme.textSecondary
                    }

                    MouseArea {
                        id: closeAboutMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: aboutDialog.close()
                    }
                }
            }

            Column {
                anchors {
                    top: aboutHeader.bottom
                    topMargin: 20
                    left: parent.left
                    right: parent.right
                    leftMargin: 24
                    rightMargin: 24
                }
                spacing: 14

                Rectangle {
                    width: parent.width
                    height: versionHero.implicitHeight + 24
                    radius: 20
                    color: root.theme.accentDim
                    border.width: 1
                    border.color: Qt.rgba(0, 0, 0, root.darkMode ? 0.0 : 0.04)

                    Column {
                        id: versionHero
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 10

                        Text {
                            text: lm.strings["about.version"] || "Version"
                            font { family: uiState.fontFamily; pixelSize: 11; bold: true }
                            color: root.theme.textSecondary
                        }

                        Row {
                            spacing: 10

                            Text {
                                text: root.versionLabel
                                font { family: uiState.fontFamily; pixelSize: 28; bold: true }
                                color: root.theme.textPrimary
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                radius: 999
                                color: Qt.rgba(1, 1, 1, root.darkMode ? 0.08 : 0.6)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, root.darkMode ? 0.05 : 0.18)
                                width: buildModeChipLabel.implicitWidth + 22
                                height: 30

                                Text {
                                    id: buildModeChipLabel
                                    anchors.centerIn: parent
                                    text: appBuildMode
                                    font { family: uiState.fontFamily; pixelSize: 11; bold: true }
                                    color: root.theme.textPrimary
                                }
                            }
                        }

                        Text {
                            text: (lm.strings["about.commit"] || "Commit") + ": " + appCommit
                            font { family: root.monoFontFamily; pixelSize: 12 }
                            color: root.theme.textSecondary
                        }
                    }
                }

                Button {
                    width: parent.width
                    text: "Copiar diagnóstico do dispositivo"
                    enabled: backend.mouseConnected
                    onClicked: {
                        var info = backend.dumpDeviceInfo()
                        if (info) { backend.copyToClipboard(info); backend.statusMessage("Diagnóstico copiado") }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: metadataColumn.implicitHeight + 2
                    radius: 18
                    color: theme.bgSubtle
                    border.width: 1
                    border.color: theme.border

                    Column {
                        id: metadataColumn
                        anchors.fill: parent
                        spacing: 0

                        Item {
                            width: parent.width
                            height: 64

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                width: 92
                                text: lm.strings["about.build_mode"] || "Build mode"
                                font { family: uiState.fontFamily; pixelSize: 11; bold: true }
                                color: theme.textSecondary
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 126
                                anchors.right: parent.right
                                anchors.rightMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                text: appBuildMode
                                font { family: uiState.fontFamily; pixelSize: 14 }
                                color: theme.textPrimary
                            }
                        }

                        Rectangle {
                            width: parent.width - 36
                            height: 1
                            x: 18
                            color: theme.border
                            opacity: 0.9
                        }

                        Item {
                            width: parent.width
                            height: 64

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                width: 92
                                text: lm.strings["about.commit"] || "Commit"
                                font { family: uiState.fontFamily; pixelSize: 11; bold: true }
                                color: theme.textSecondary
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 126
                                anchors.right: parent.right
                                anchors.rightMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                text: appCommit
                                font { family: root.monoFontFamily; pixelSize: 13 }
                                color: theme.textPrimary
                            }
                        }

                        Rectangle {
                            width: parent.width - 36
                            height: 1
                            x: 18
                            color: theme.border
                            opacity: 0.9
                        }

                        Item {
                            width: parent.width
                            height: launchPathValue.implicitHeight + 34

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 18
                                anchors.top: parent.top
                                anchors.topMargin: 18
                                width: 92
                                text: lm.strings["about.launch_path"] || "Launch path"
                                font { family: uiState.fontFamily; pixelSize: 11; bold: true }
                                color: theme.textSecondary
                            }

                            Text {
                                id: launchPathValue
                                anchors.left: parent.left
                                anchors.leftMargin: 126
                                anchors.right: parent.right
                                anchors.rightMargin: 18
                                anchors.top: parent.top
                                anchors.topMargin: 18
                                text: appLaunchPath
                                wrapMode: Text.WrapAnywhere
                                font { family: root.monoFontFamily; pixelSize: 12 }
                                color: theme.textPrimary
                            }
                        }
                    }
                }
            }

        }
    }

    Rectangle {
        id: toast
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: 24
        }
        width: toastText.implicitWidth + 32
        height: 38
        radius: 19
        color: root.theme.accent
        opacity: 0
        visible: opacity > 0

        Text {
            id: toastText
            anchors.centerIn: parent
            font {
                family: uiState.fontFamily
                pixelSize: 12
                bold: true
            }
            color: root.theme.bgSidebar
        }

        Behavior on opacity { NumberAnimation { duration: 200 } }

        function show(msg) {
            toastText.text = msg
            toast.opacity = 1
            toastTimer.restart()
        }

        Timer {
            id: toastTimer
            interval: 2000
            onTriggered: toast.opacity = 0
        }
    }

    // Hide-to-tray: every "close window" idiom on every supported platform routes through
    // dismiss() so the engine and tray icon keep running. macOS LSUIElement bundles depend
    // on this because the Dock close button never terminates the process; Linux and Windows
    // tray builds inherit the same behavior for consistency.
    function dismiss() {
        if (!root.visible) {
            return
        }
        root.hide()
    }

    onClosing: function(close) {
        close.accepted = false
        root.dismiss()
    }

    // LSUIElement apps have no platform menu bar binding StandardKey.Close to Cmd-W, and
    // Ctrl/Cmd+M mirrors the OS "minimize" idiom. Keep these scoped to the main window
    // and disable them while any blocking dialog / shortcut-capture overlay is open so
    // typing flows cannot get swallowed by a global hide-to-tray shortcut.
    Shortcut {
        // On macos StandardKey.Close is Cmd-W, Cmd-F4 and Close.
        // For multiple shortcuts, sequences needs to be an array.
        sequences: [StandardKey.Close]
        context: Qt.WindowShortcut
        enabled: root.visible && !root.shortcutsBlocked
        onActivated: root.dismiss()
    }

    Shortcut {
        sequence: "Ctrl+M"
        context: Qt.WindowShortcut
        enabled: root.visible && !root.shortcutsBlocked
        onActivated: root.dismiss()
    }

    // Keep Esc on the same main-window path; blocking dialogs and the key-capture overlay
    // own Escape while open, so dismiss() only runs when the real shell is frontmost.
    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.visible && !root.shortcutsBlocked
        onActivated: root.dismiss()
    }

    Connections {
        target: backend
        function onStatusMessage(msg) { toast.show(msg) }
    }
}
