"""Behavior of user-created action sequences, without launching real apps."""
from copy import deepcopy
from threading import Event
from unittest.mock import Mock, patch
import sys

import pytest

from core.config import DEFAULT_CONFIG
from core.key_simulator import ACTIONS
from core.smart_actions import SmartActionRunner, normalize_steps


def test_validation_preserves_order_and_accepts_safe_step_types():
    source = [
        {"type": "action", "value": "copy"},
        {"type": "action", "value": "custom:ctrl+shift+a"},
        {"type": "delay", "value": "100"},
        {"type": "url", "value": "https://example.com/work"},
        {"type": "app", "value": r"C:\\Program Files\\App\\app.exe"},
        {"type": "text", "value": "Olá!"},
    ]
    copy = deepcopy(source)
    clean = normalize_steps(source, ACTIONS)
    assert [step["type"] for step in clean] == ["action", "action", "delay", "url", "app", "text"]
    assert clean[2]["value"] == 100
    assert source == copy


@pytest.mark.parametrize("steps", [
    [], [{"type": "action", "value": "smart:recursive"}],
    [{"type": "action", "value": "activate_actions_ring"}],
    [{"type": "delay", "value": 999999}],
    [{"type": "url", "value": "javascript:alert(1)"}],
    [{"type": "url", "value": "https://"}],
    [{"type": "app", "value": "relative.exe"}],
    [{"type": "text", "value": ""}],
    [{"type": "text", "value": "x" * 1001}],
    [{"type": "action", "value": "custom:ctrl+"}],
    [{"type": "action", "value": "copy"}] * 17,
])
def test_invalid_sequences_are_rejected(steps):
    with pytest.raises(ValueError):
        normalize_steps(steps, ACTIONS)


def test_runner_executes_steps_in_order_without_blocking_caller():
    events = []
    runner = SmartActionRunner(lambda x: events.append(("action", x)),
        open_url=lambda x: events.append(("url", x)),
        open_app=lambda x: events.append(("app", x)),
        type_text=lambda x: events.append(("text", x)))
    thread = runner.start([
        {"type": "action", "value": "copy"}, {"type": "delay", "value": 100},
        {"type": "url", "value": "https://example.com"},
        {"type": "app", "value": "app"}, {"type": "text", "value": "olá"},
    ])
    thread.join(timeout=2)
    assert not thread.is_alive()
    assert events == [("action", "copy"), ("url", "https://example.com"), ("app", "app"), ("text", "olá")]


def test_cancelling_a_delay_prevents_later_actions():
    first = Event()
    events = []
    def dispatch(value):
        events.append(value)
        first.set()
    runner = SmartActionRunner(dispatch)
    worker = runner.start([{"type": "action", "value": "copy"},
                           {"type": "delay", "value": 10000},
                           {"type": "action", "value": "paste"}])
    assert first.wait(1)
    runner.cancel()
    worker.join(timeout=1)
    assert not worker.is_alive()
    assert events == ["copy"]


def test_backend_saves_and_deletes_reusable_action_without_stale_references():
    from ui.backend import Backend
    cfg = deepcopy(DEFAULT_CONFIG)
    cfg["profiles"]["work"] = {"label": "Trabalho", "apps": ["work.exe"], "mappings": {}}
    with (patch("ui.backend.load_config", return_value=cfg), patch("ui.backend.save_config"),
          patch("ui.backend.supports_login_startup", return_value=False)):
        backend = Backend()
        result = backend.saveSmartAction("", "Minha rotina", [{"type": "action", "value": "copy"}])
        assert result["ok"]
        action_id = result["id"]
        assert backend.actionLabelFor(action_id) == "Minha rotina"
        backend.setActionsRingSlots([action_id, {"type": "folder", "label": "Pasta", "children": [action_id]}])
        cfg["profiles"]["work"]["mappings"]["actions_ring_slots"] = [action_id, "paste", "none", "none"]
        assert backend.deleteSmartAction(action_id)
        assert backend.actionsRingSlots[0] == "none"
        assert backend.actionsRingSlots[1]["children"][0] == "none"
        assert cfg["profiles"]["work"]["mappings"]["actions_ring_slots"][0] == "none"
        assert not backend.smartActions


def test_ring_size_is_saved_and_rejects_unknown_values():
    from ui.backend import Backend
    cfg = deepcopy(DEFAULT_CONFIG)
    with (patch("ui.backend.load_config", return_value=cfg), patch("ui.backend.save_config"),
          patch("ui.backend.supports_login_startup", return_value=False)):
        backend = Backend()
        assert backend.actionsRingSize == "medium"
        backend.setActionsRingSize("large")
        assert backend.actionsRingSize == "large"
        assert cfg["settings"]["actions_ring_size"] == "large"
        backend.setActionsRingSize("unknown")
        assert backend.actionsRingSize == "large"


def test_engine_dispatches_saved_smart_action():
    from core.engine import Engine
    engine = Engine.__new__(Engine)
    engine.cfg = {"settings": {"smart_actions": [{"id": "smart:123", "name": "Rotina", "steps": [
        {"type": "action", "value": "copy"}, {"type": "delay", "value": 200}]}]}}
    engine._smart_runner = Mock()
    engine._emit_status = Mock()
    engine._dispatch_action("smart:123")
    engine._smart_runner.start.assert_called_once_with([
        {"type": "action", "value": "copy"}, {"type": "delay", "value": 200}])
    engine._dispatch_action("smart:missing")
    engine._emit_status.assert_called_once()


@pytest.mark.skipif(sys.platform != "win32", reason="Windows Unicode SendInput")
def test_windows_text_input_sends_utf16_without_using_clipboard():
    from core import smart_actions
    captured = []
    def send(count, inputs, size):
        captured.extend((entry.union.ki.wScan, entry.union.ki.dwFlags) for entry in inputs)
        return count
    with patch("core.key_simulator.SendInput", side_effect=send):
        smart_actions._type_text("A🙂")
    assert [unit for unit, _flags in captured[::2]] == [0x41, 0xD83D, 0xDE42]
    assert all(flag & 0x4 for _unit, flag in captured)


@pytest.mark.skipif(sys.platform != "win32", reason="Windows application shortcuts")
def test_windows_app_shortcuts_use_documented_key_combinations():
    from core import key_simulator as keys
    assert ACTIONS["teams_toggle_mic"]["keys"] == [keys.VK_CONTROL, keys.VK_SHIFT, 0x4D]
    assert ACTIONS["teams_toggle_video"]["keys"] == [keys.VK_CONTROL, keys.VK_SHIFT, 0x4F]
    assert ACTIONS["teams_raise_hand"]["keys"] == [keys.VK_CONTROL, keys.VK_SHIFT, 0x4B]
    assert ACTIONS["excel_toggle_filter"]["keys"] == [keys.VK_CONTROL, keys.VK_SHIFT, 0x4C]
    assert ACTIONS["browser_reopen_tab"]["keys"] == [keys.VK_CONTROL, keys.VK_SHIFT, keys.VK_T]
    assert ACTIONS["outlook_new_message"]["keys"] == [keys.VK_CONTROL, keys.VK_N]
    assert ACTIONS["outlook_reply_all"]["keys"] == [keys.VK_CONTROL, keys.VK_SHIFT, 0x52]
    assert ACTIONS["zoom_toggle_mic"]["keys"] == [keys.VK_MENU, keys.VK_A]
    assert ACTIONS["zoom_toggle_video"]["keys"] == [keys.VK_MENU, keys.VK_V]
