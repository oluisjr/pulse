"""Exercise the real QML shell, the collapsible profile panel and quick window."""
from pathlib import Path
import os
import subprocess
import sys
import textwrap


def test_profile_panel_and_quick_controls_open():
    root = Path(__file__).resolve().parents[1]
    script = textwrap.dedent(r'''
        import copy, faulthandler, os, sys, tempfile
        from unittest.mock import patch
        from PySide6.QtCore import QObject, QPoint, Qt, QUrl
        from PySide6.QtTest import QTest
        from PySide6.QtWidgets import QApplication
        from PySide6.QtQml import QQmlApplicationEngine
        from core.config import DEFAULT_CONFIG
        from core.device_layouts import get_device_layout
        from ui.backend import Backend
        from ui.locale_manager import LocaleManager
        from main_qml import UiState, AppIconProvider, SystemIconProvider

        faulthandler.dump_traceback_later(20, repeat=True)
        app = QApplication([])
        with patch('ui.backend.load_config', return_value=copy.deepcopy(DEFAULT_CONFIG)), \
             patch('ui.backend.supports_login_startup', return_value=False):
            backend = Backend(root_dir=os.environ['PULSE_REPO'])
        backend._mouse_connected = True
        backend._device_display_name = 'MX Master 3S'
        backend._connected_device_key = 'mx_master_3s'
        backend._device_layout = get_device_layout('mx_master_3s')
        state = UiState(app)
        locale = LocaleManager(language='pt_BR')
        engine = QQmlApplicationEngine()
        engine.addImageProvider('appicons', AppIconProvider(os.environ['PULSE_REPO']))
        engine.addImageProvider('systemicons', SystemIconProvider())
        context = engine.rootContext()
        properties = {'backend':backend, 'uiState':state, 'lm':locale,
            'launchHidden':False, 'viewer3dAvailable':False, 'viewer3dUrl':QUrl(),
            'appVersion':'0.3.0', 'appBuildMode':'test', 'appCommit':'test',
            'appLaunchPath':'Pulse.exe'}
        for name, value in properties.items(): context.setContextProperty(name, value)
        engine.load(QUrl.fromLocalFile(os.path.join(os.environ['PULSE_REPO'], 'ui', 'qml', 'Main.qml')))
        assert engine.rootObjects(), 'Main.qml failed to load'
        window = engine.rootObjects()[0]
        def visual_children(item):
            yield item
            if hasattr(item, 'childItems'):
                for child in item.childItems():
                    yield from visual_children(child)
        def click_item(item):
            point = item.mapToScene(item.boundingRect().center()).toPoint()
            QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, point)
        QTest.qWait(250)
        assert window.title() == 'Pulse'
        # The dock overlays the entire content area instead of reserving an
        # opaque footer: scrolling content can pass behind the glass.
        stack = window.findChild(QObject, 'pulseContentStack')
        dock = window.findChild(QObject, 'pulseFloatingDock')
        assert stack and dock
        assert abs(stack.property('height') - window.contentItem().height()) < 1
        assert dock.mapToScene(dock.boundingRect().center()).y() < stack.property('height')
        panel = window.findChild(QObject, 'profileSidebar')
        toggle = window.findChild(QObject, 'profileSidebarToggle')
        assert panel and toggle and panel.property('width') > 200
        center = toggle.mapToScene(toggle.boundingRect().center()).toPoint()
        QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, center)
        QTest.qWait(250)
        assert panel.property('width') == 64
        assert window.findChild(QObject, 'pulseOpen3D').property('visible')

        # General settings are organized into focused categories.
        window.openPage(1)
        QTest.qWait(150)
        general = window.findChild(QObject, 'pulseGeneralSettings')
        assert general is not None, 'General settings failed to load'
        assert window.findChild(QObject, 'pulseScrollDirectionSettings').property('visible')
        assert not window.findChild(QObject, 'pulseAppearanceSettings').property('visible')
        tab = next(item for item in visual_children(general) if item.objectName() == 'settingsTab_app')
        click_item(tab)
        QTest.qWait(50)
        assert window.findChild(QObject, 'pulseAppearanceSettings').property('visible')
        assert not window.findChild(QObject, 'pulseScrollDirectionSettings').property('visible')
        general.setProperty('selectedSection', 'captures')
        QTest.qWait(50)
        assert window.findChild(QObject, 'pulseScreenshotSettings').property('visible')
        assert not window.findChild(QObject, 'pulseAppearanceSettings').property('visible')

        window.openPage(3)
        QTest.qWait(250)
        settings = window.findChild(QObject, 'pulseRingSettings')
        assert settings is not None, 'Ring settings failed to load'
        # Selecting the left bubble reveals the existing screenshot folder.
        dot = next(item for item in visual_children(settings) if item.objectName() == 'ringPosition_3')
        click_item(dot)
        QTest.qWait(50)
        assert settings.property('selectedSlot') == 3
        folders = [item for item in visual_children(settings)
                   if item.objectName() == 'pulseRingFolderEditor']
        assert any(folder.property('visible') for folder in folders), 'Screenshot folder editor not visible'
        with patch('ui.backend.save_config'):
            folder_name = next(item for item in visual_children(settings) if item.objectName() == 'ringFolderName')
            folder_name.forceActiveFocus()
            QTest.keyClick(window, Qt.Key_A, Qt.ControlModifier)
            for index, char in enumerate('ESTUDOS'):
                QTest.keyClick(window, getattr(Qt, 'Key_' + char), Qt.ShiftModifier if index == 0 else Qt.NoModifier)
            typed_name = folder_name.property('text')
            # Moving to another position must save the edited name first.
            click_item(next(item for item in visual_children(settings) if item.objectName() == 'ringPosition_0'))
            QTest.qWait(50)
            assert backend.actionsRingSlots[3]['label'] == typed_name and typed_name.lower() == 'estudos'
        with patch('ui.backend.save_config'):
            # The folder choice in the action selector creates an editable folder.
            settings.selectAction(0)
            assert backend.actionsRingSlots[0]['type'] == 'folder'
            settings.rebuildChild(0, 0, 'copy')
            settings.rebuildChild(0, 1, 'paste')
            settings.renameFolder(0, 'Atalhos')
        assert backend.actionsRingSlots[0]['label'] == 'Atalhos'
        assert backend.actionsRingSlots[0]['children'][:2] == ['copy', 'paste']
        with patch('ui.backend.save_config'):
            for _ in range(4): settings.addSlot()
            assert len(backend.actionsRingSlots) == 8
            settings.addSlot()
            assert len(backend.actionsRingSlots) == 8
            settings.chooseSlot(0)
            for _ in range(5): settings.addChild()
            assert len(backend.actionsRingSlots[0]['children']) == 9
            settings.rebuildChild(0, 8, 'undo')
            settings.rebuildChild(0, 1, 'paste')
            assert backend.actionsRingSlots[0]['children'][8] == 'undo'
            settings.requestRemoval('child', 8)
            QTest.qWait(50)
            confirm = window.findChild(QObject, 'ringRemoveConfirm')
            assert confirm.property('visible')
            confirm.reject()
            assert len(backend.actionsRingSlots[0]['children']) == 9
            settings.requestRemoval('child', 8)
            confirm.accept()
            QTest.qWait(200)
            assert len(backend.actionsRingSlots[0]['children']) == 8
            settings.requestRemoval('slot', 7)  # Empty slots are removed directly.
            assert len(backend.actionsRingSlots) == 7
            settings.chooseSlot(6)
            smart_index = next(i for i, action in enumerate(backend.ringTopActions) if action['id'] == '__smart__')
            settings.selectAction(smart_index)
            QTest.qWait(50)
            smart = window.findChild(QObject, 'pulseSmartActionDialog')
            assert smart.property('visible')
            smart.findChild(QObject, 'smartActionName').setProperty('text', 'Rotina')
            smart.addStep()
            smart.updateType(1, 'delay')
            smart.updateValue(1, 700)
            smart.save()
            QTest.qWait(200)
            smart_id = backend.actionsRingSlots[6]
            assert smart_id.startswith('smart:')
            assert backend.smartActionInfo(smart_id)['steps'] == [
                {'type': 'action', 'value': 'copy'}, {'type': 'delay', 'value': 700}]
            smart.edit(smart_id, 6, -1)
            assert smart.property('visible')
            smart.close()
            QTest.qWait(500)
            scope = next(item for item in visual_children(settings) if item.objectName() == 'ringScopePerApp')
            click_item(scope)
            QTest.qWait(50)
            assert not backend.actionsRingUseGlobal, (scope.mapToScene(scope.boundingRect().center()), scope.property('visible'), smart.property('visible'))
            assert window.findChild(QObject, 'ringProfileCombo').property('visible')

        # Search by an unaccented Portuguese term filters the action picker.
        window.openPage(0)
        mouse = window.findChild(QObject, 'pulseMousePage')
        mouse.setProperty('selectedButton', 'xbutton1')
        mouse.setProperty('actionSearch', 'proxima')
        QTest.qWait(50)
        filtered = mouse.property('filteredActions').toVariant()
        assert filtered and any('next' in action['id'] for action in filtered), filtered
        mouse.setProperty('actionSearch', 'zzzzzz')
        assert not mouse.property('filteredActions').toVariant()
        mouse.setProperty('selectedButton', 'xbutton2')
        assert mouse.property('actionSearch') == ''
        # The quick panel must open even when the main window is in the tray.
        window.hide()
        window.openQuickControls()
        QTest.qWait(100)
        quick = window.findChild(QObject, 'pulseQuickControls')
        assert quick is not None and quick.property('visible')
        assert not quick.findChild(QObject, 'pulseQuickSmartShift').property('enabled')
        assert not window.property('visible')
        open_settings = quick.findChild(QObject, 'pulseQuickOpenSettings')
        point = open_settings.mapToScene(open_settings.boundingRect().center()).toPoint()
        QTest.mouseClick(quick, Qt.LeftButton, Qt.NoModifier, point)
        QTest.qWait(50)
        assert window.property('visible') and window.property('currentPage') == 1
        assert not quick.property('visible')
        window.close()
    ''')
    with tempfile_directory() as directory:
        env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
                   XDG_CONFIG_HOME=directory, XDG_STATE_HOME=directory,
                   XDG_DATA_HOME=directory, APPDATA=directory, LOCALAPPDATA=directory,
                   PULSE_REPO=str(root))
        try:
            result = subprocess.run([sys.executable, '-c', script], env=env,
                                    capture_output=True, text=True, timeout=45)
        except subprocess.TimeoutExpired as exc:
            details = exc.stderr.decode(errors='replace') if isinstance(exc.stderr, bytes) else exc.stderr
            raise AssertionError(f'QML UI test timed out.\n{details}') from exc
    assert result.returncode == 0, result.stdout + result.stderr


def tempfile_directory():
    import tempfile
    return tempfile.TemporaryDirectory(prefix='pulse-ui-')
