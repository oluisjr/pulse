"""Try the actual online viewer in the CI desktop environment, without a mouse."""
from pathlib import Path
import sys
import time

from PySide6.QtCore import QCoreApplication, QUrl, Qt
from PySide6.QtWebEngineQuick import QtWebEngineQuick

QCoreApplication.setAttribute(Qt.ApplicationAttribute.AA_ShareOpenGLContexts)
QtWebEngineQuick.initialize()

from PySide6.QtWidgets import QApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow


def main():
    root = Path(__file__).resolve().parents[1]
    app = QApplication([sys.argv[0], '-platform', 'offscreen'])
    engine = QQmlEngine()
    engine.rootContext().setContextProperty(
        'viewer3dUrl', QUrl.fromLocalFile(str(root / 'ui' / 'viewer' / 'mouse3d.html')))
    component = QQmlComponent(engine, QUrl.fromLocalFile(str(root / 'ui' / 'qml' / 'Mouse3DViewer.qml')))
    viewer = component.create()
    if viewer is None:
        print('3D component error:', [error.toString() for error in component.errors()])
        return 2
    window = QQuickWindow()
    window.resize(800, 600)
    viewer.setParentItem(window.contentItem())
    viewer.setWidth(800)
    viewer.setHeight(600)
    window.show()
    deadline = time.monotonic() + 35
    while time.monotonic() < deadline:
        app.processEvents()
        if viewer.property('ready'):
            print('3D model: ready')
            return 0
        message = str(viewer.property('message'))
        if 'Não foi possível' in message or 'não conseguiu' in message:
            print('3D model:', message)
            return 2
        time.sleep(0.05)
    print('3D model timed out:', viewer.property('message'))
    return 2


if __name__ == '__main__':
    sys.exit(main())
