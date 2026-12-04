"""Exercise the radial menu with Qt, including real pointer activation."""
import os
from pathlib import Path
import subprocess
import sys
import textwrap


def test_radial_actions_activates_supported_mapping_and_more():
    qml_directory = (Path(__file__).resolve().parents[1] / 'ui' / 'qml').as_uri()
    script = textwrap.dedent(r"""
        import os
        from PySide6.QtCore import QUrl, Qt, QPoint
        from PySide6.QtGui import QGuiApplication
        from PySide6.QtQml import QQmlComponent, QQmlEngine
        from PySide6.QtTest import QTest
        app = QGuiApplication([])
        engine = QQmlEngine()
        component = QQmlComponent(engine)
        qml = r'''import QtQuick
        import "QML_DIRECTORY" as Pulse
        Window {
            id: root
            width: 360; height: 360; visible: true
            property string action: ""
            property bool openedMore: false
            Pulse.RadialActions {
                anchors.centerIn: parent
                theme: ({bgElevated: "#0f172a", accent: "#00d4aa", bgCard: "#16213e", bgSidebar: "#0b1220", textPrimary: "#edf2f7", textSecondary: "#9aa4b6", border: "#263246"})
                labels: ({"radial.title":"Ações rápidas", "radial.copy":"Copiar", "radial.paste":"Colar", "radial.undo":"Desfazer", "radial.task_view":"Tarefas", "radial.gestures":"Gestos", "radial.shortcut":"Atalho", "radial.more":"Todas"})
                availableActions: [{id:"copy"}, {id:"paste"}]
                allowGestures: false
                onChosen: function(id) { root.action = id }
                onMoreRequested: root.openedMore = true
            }
        }'''.replace('QML_DIRECTORY', os.environ['PULSE_QML_DIRECTORY'])
        component.setData(qml.encode(), QUrl('file:///tmp/pulse-test.qml'))
        assert not component.isError(), [e.toString() for e in component.errors()]
        window = component.create()
        assert window is not None, [e.toString() for e in component.errors()]
        QTest.qWait(100)
        # Three options (copy, paste, all) are arranged around the circle.
        QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(180, 83))
        assert window.property('action') == 'copy'
        QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(96, 229))
        assert window.property('openedMore') is True
        window.close()
    """)
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
               PULSE_QML_DIRECTORY=qml_directory)
    result = subprocess.run([sys.executable, '-c', script], env=env, capture_output=True, text=True, timeout=20)
    assert result.returncode == 0, result.stdout + result.stderr
