"""Behavioral tests for ring folders and outside-click dismissal."""
from copy import deepcopy
from unittest.mock import Mock, patch
from types import SimpleNamespace

from core.actions_ring import ActionsRingController, normalize_ring_slots
from core.config import DEFAULT_CONFIG, _default_actions_ring_slots, _migrate


def make_controller():
    slots = ["task_view", {"type": "folder", "label": "Capturas",
                            "children": ["screenshot_region_clip", "screenshot_full_file"]},
             "play_pause", "win_d"]
    show, hide, execute = Mock(), Mock(), Mock()
    controller = ActionsRingController(slots, 200, execute, Mock(), show, hide)
    return controller, show, hide, execute


def test_folder_opens_submenu_back_restores_parent_and_leaf_executes():
    controller, show, hide, execute = make_controller()
    controller.on_click()
    controller.on_toggle_select(1)
    assert controller.state == controller.SHOWING_TOGGLE
    assert controller.depth == 1
    assert show.call_args.args == (["screenshot_region_clip", "screenshot_full_file"], True)
    execute.assert_not_called()
    hide.assert_not_called()
    controller.on_toggle_back()
    assert controller.depth == 0
    assert show.call_args.args[0][1]["label"] == "Capturas"
    controller.on_toggle_select(1)
    controller.on_toggle_select(0)
    assert controller.state == controller.IDLE
    hide.assert_called_once()
    execute.assert_called_once_with("screenshot_region_clip")
    controller.on_click()
    assert controller.depth == 0
    assert show.call_args.args[0][1]["type"] == "folder"


def test_selecting_folder_from_held_mode_opens_interactive_submenu():
    controller, show, hide, execute = make_controller()
    controller.on_button_down()
    controller._on_hold_triggered()
    controller.on_button_up(sector_override=1)
    assert controller.state == controller.SHOWING_TOGGLE
    assert controller.depth == 1
    assert show.call_args.args[1] is True
    hide.assert_not_called()
    execute.assert_not_called()
    controller.on_toggle_dismiss()
    assert controller.state == controller.IDLE
    assert controller.depth == 0
    hide.assert_called_once()


def test_dismiss_during_hold_prevents_action_on_release():
    controller, show, hide, execute = make_controller()
    controller.on_button_down()
    controller._on_hold_triggered()
    controller.on_toggle_dismiss()
    controller.on_button_up(sector_override=0)
    assert controller.state == controller.IDLE
    hide.assert_called_once()
    execute.assert_not_called()


def test_migration_adds_folder_only_to_unmodified_default():
    old = ["task_view", "play_pause", "win_d", "screenshot_region_clip"]
    custom = ["copy", "play_pause", "win_d", "screenshot_region_clip"]
    cfg = {"version": 11, "settings": {"actions_ring_slots": old}, "profiles": {
        "default": {"mappings": {"actions_ring_slots": list(old)}, "apps": []},
        "work": {"mappings": {"actions_ring_slots": list(custom)}, "apps": []},
    }}
    migrated = _migrate(deepcopy(cfg))
    assert migrated["settings"]["actions_ring_slots"] == _default_actions_ring_slots()
    assert migrated["profiles"]["work"]["mappings"]["actions_ring_slots"] == custom
    assert migrated["version"] == 12


def test_slot_normalization_pads_and_sanitizes_malformed_folders():
    result = normalize_ring_slots([{"type": "folder", "label": "", "children": ["copy"]}, 17])
    assert result[0] == {"type": "folder", "label": "Pasta", "children": ["copy", "none", "none", "none"]}
    assert result[1:] == ["none", "none", "none"]


def test_eight_root_slots_and_nine_folder_actions_are_preserved():
    children = [f"custom:ctrl+{i}" for i in range(1, 10)]
    folder = {"type": "folder", "label": "Trabalho", "children": children}
    original = ["copy", "paste", "undo", "none", "play_pause", "win_d", "task_view", folder]
    result = normalize_ring_slots(original)
    assert len(result) == 8
    assert result[7]["children"] == children
    assert original[7]["children"] == children
    show, hide, execute = Mock(), Mock(), Mock()
    controller = ActionsRingController(result, 200, execute, Mock(), show, hide)
    controller.on_click()
    controller.on_toggle_select(7)
    assert len(show.call_args.args[0]) == 9
    controller.on_toggle_select(8)
    execute.assert_called_once_with("custom:ctrl+9")


def test_global_click_outside_dismisses_inside_does_not():
    from ui.backend import Backend
    overlay = SimpleNamespace(contains_global=Mock(return_value=False))
    owner = SimpleNamespace(_ring_visible=True, _ring_generation=7,
                            _ring_overlay=overlay, _onRingCancelled=Mock())
    Backend._handleRingGlobalClick(owner, 6)  # A click from the previous menu cannot close a submenu.
    owner._onRingCancelled.assert_not_called()
    Backend._handleRingGlobalClick(owner, 7)
    owner._onRingCancelled.assert_called_once()
    overlay.contains_global.return_value = True
    Backend._handleRingGlobalClick(owner, 7)
    owner._onRingCancelled.assert_called_once()


def test_action_is_dispatched_only_after_the_popup_is_hidden():
    from ui.backend import Backend
    engine = SimpleNamespace(run_ring_action=Mock())
    overlay = SimpleNamespace(isVisible=Mock(return_value=True))
    owner = SimpleNamespace(_pending_ring_actions=[], _ring_overlay=overlay, _engine=engine)
    owner._flushRingActions = lambda: Backend._flushRingActions(owner)
    Backend._handleRingAction(owner, 'screenshot_region_clip')
    engine.run_ring_action.assert_not_called()
    with patch('ui.backend.QTimer.singleShot') as timer:
        Backend._flushRingActions(owner)
    engine.run_ring_action.assert_not_called()
    assert timer.call_args.args[0] == 80
    timer.call_args.args[1]()
    engine.run_ring_action.assert_called_once_with('screenshot_region_clip')


def test_reopening_during_fade_does_not_interrupt_pending_action():
    from ui.backend import Backend
    engine = SimpleNamespace(ring_toggle_dismiss=Mock())
    owner = SimpleNamespace(_pending_ring_actions=['screenshot_region_clip'], _engine=engine)
    Backend._handleShowRing(owner, [], True, False)
    engine.ring_toggle_dismiss.assert_called_once()
    assert owner._pending_ring_actions == ['screenshot_region_clip']


def test_folder_edits_can_be_specific_to_one_profile():
    from ui.backend import Backend
    cfg = deepcopy(DEFAULT_CONFIG)
    cfg['profiles']['work'] = {'label': 'Trabalho', 'apps': ['work.exe'], 'mappings': {}}
    with (patch('ui.backend.load_config', return_value=cfg),
          patch('ui.backend.save_config'),
          patch('ui.backend.supports_login_startup', return_value=False)):
        backend = Backend()
        global_slots = deepcopy(backend.actionsRingSlots)
        backend.setActionsRingUseGlobal(False)
        backend.setRingEditProfile('work')
        assert backend.actionsRingSlots == global_slots
        backend.setActionsRingSlots([{'type': 'folder', 'label': 'Trabalho',
                                      'children': ['copy', 'paste']}])
        assert backend.actionsRingSlots[0]['children'][:2] == ['copy', 'paste']
        assert backend._cfg['settings']['actions_ring_slots'] == global_slots
