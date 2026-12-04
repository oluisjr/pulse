"""The Windows hook observes outside clicks but never consumes them."""
import sys
from types import SimpleNamespace
from unittest.mock import Mock, patch

import pytest


@pytest.mark.skipif(sys.platform != 'win32', reason='Windows low-level hook')
def test_click_callback_keeps_normal_windows_click_passthrough():
    from core import mouse_hook_windows as win
    hook = win.MouseHook()
    callback = Mock()
    hook.set_global_click_callback(callback)
    hook._should_intercept_events = Mock(return_value=False)
    event = SimpleNamespace(contents=SimpleNamespace(mouseData=0, flags=0,
                                                     dwExtraInfo=0, pt=SimpleNamespace(x=5, y=5)))
    with patch.object(win, 'CallNextHookEx', return_value=123) as next_hook:
        assert hook._low_level_handler_inner(win.HC_ACTION, win.WM_LBUTTONDOWN, event) == 123
        callback.assert_called_once_with()
        next_hook.assert_called_once()
        event.contents.flags = win.INJECTED_FLAG
        hook._low_level_handler_inner(win.HC_ACTION, win.WM_RBUTTONDOWN, event)
        callback.assert_called_once_with()
