"""Exercise the actual popup, including animation, folders and back navigation."""
import os
import subprocess
import sys
import textwrap


def test_glass_ring_pop_folder_back_and_select():
    script = textwrap.dedent(r'''
        from PySide6.QtCore import QPoint, Qt
        from PySide6.QtTest import QTest
        from PySide6.QtWidgets import QApplication
        from core.actions_ring import ActionsRingController
        from ui.actions_ring_overlay import ActionsRingOverlay

        app = QApplication([])
        overlay = ActionsRingOverlay()
        executed = []
        slots = ['copy', {'type':'folder', 'label':'Capturas',
                          'children':['screenshot_region_clip', 'screenshot_full_file']},
                 'play_pause', 'win_d']
        def show(items, interactive):
            descriptors = [{'id':'folder', 'label':x['label'], 'folder':True}
                           if isinstance(x,dict) else {'id':x, 'label':x, 'folder':False}
                           for x in items]
            center = overlay.global_center() if overlay.isVisible() else QPoint(400, 350)
            overlay.show_ring(center.x(), center.y(), descriptors, interactive=interactive,
                              has_parent=controller.depth > 0)
        controller = ActionsRingController(slots, 200, executed.append, lambda _:None,
                                           show, overlay.hide_ring)
        overlay.action_selected.connect(controller.on_toggle_select)
        overlay.cancelled.connect(controller.on_toggle_dismiss)
        overlay.back_requested.connect(controller.on_toggle_back)
        controller.on_click()
        assert overlay.isVisible() and overlay._appear_progress < 1
        QTest.qWait(270)
        assert overlay._appear_progress == 1
        assert overlay.contains_global(overlay.global_center())
        assert not overlay.contains_global(overlay.global_center() + QPoint(170, 0))
        folder_pos = overlay._content_position(1, 4).toPoint()
        QTest.mouseClick(overlay, Qt.LeftButton, Qt.NoModifier, folder_pos)
        assert controller.depth == 1 and overlay._has_parent
        QTest.qWait(250)
        QTest.mouseClick(overlay, Qt.LeftButton, Qt.NoModifier, overlay._center.toPoint())
        assert controller.depth == 0 and not overlay._has_parent
        QTest.qWait(250)
        QTest.mouseClick(overlay, Qt.LeftButton, Qt.NoModifier, overlay._content_position(1,4).toPoint())
        QTest.qWait(250)
        QTest.mouseClick(overlay, Qt.LeftButton, Qt.NoModifier, overlay._content_position(0,2).toPoint())
        assert executed == ['screenshot_region_clip']
        QTest.qWait(180)
        assert not overlay.isVisible()
        # Dense folders still show and select all nine distinct bubbles.
        hits = []
        overlay.action_selected.connect(hits.append)
        nine = [{'id':'copy', 'label':'Copy ' + str(i), 'folder':False} for i in range(9)]
        overlay.show_ring(400, 350, nine, ring_diameter=380, interactive=True)
        QTest.qWait(270)
        assert len(overlay._items) == 9
        positions = [overlay._content_position(i, 9).toPoint() for i in range(9)]
        assert len({(p.x(), p.y()) for p in positions}) == 9
        QTest.mouseClick(overlay, Qt.LeftButton, Qt.NoModifier, positions[8])
        assert hits == [8]
        overlay.hide_ring()
    ''')
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software')
    result = subprocess.run([sys.executable, '-c', script], env=env,
                            capture_output=True, text=True, timeout=20)
    assert result.returncode == 0, result.stdout + result.stderr
