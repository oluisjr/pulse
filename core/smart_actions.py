"""Small, local action sequences for the Pulse ring.

Sequences are data, not downloaded plugins. They run off the mouse hook and
can be cancelled while waiting, so a delay never freezes the interface.
"""
from __future__ import annotations

import ntpath
import os
import subprocess
import sys
import threading
import webbrowser
from urllib.parse import urlsplit

from core.key_registry import canonical_shortcut_text

MAX_STEPS = 16
MAX_TEXT_LENGTH = 1000
MAX_DELAY_MS = 10000


def normalize_steps(steps, valid_actions):
    """Validate and copy a sequence without executing or mutating it."""
    if not isinstance(steps, (list, tuple)) or not 1 <= len(steps) <= MAX_STEPS:
        raise ValueError("Escolha entre 1 e 16 etapas.")
    result = []
    for step in steps:
        if not isinstance(step, dict):
            raise ValueError("Etapa inválida.")
        kind = step.get("type")
        value = step.get("value", "")
        if kind == "action":
            if not isinstance(value, str):
                raise ValueError("Escolha uma ação para cada etapa.")
            if value.startswith("custom:"):
                try:
                    value = "custom:" + canonical_shortcut_text(value[7:], platform_name=sys.platform)
                except ValueError as exc:
                    raise ValueError("Atalho inválido. Use, por exemplo, ctrl+shift+a.") from exc
            elif value not in valid_actions or value in {"none", "activate_actions_ring"}:
                raise ValueError("Escolha uma ação disponível para cada etapa.")
            result.append({"type": kind, "value": value})
        elif kind == "delay":
            try:
                delay = int(value)
            except (TypeError, ValueError, OverflowError) as exc:
                raise ValueError("O tempo de espera deve ser um número em milissegundos.") from exc
            if not 100 <= delay <= MAX_DELAY_MS:
                raise ValueError("Use uma espera entre 100 e 10000 ms.")
            result.append({"type": kind, "value": delay})
        elif kind == "url":
            if not isinstance(value, str) or len(value) > 2048:
                raise ValueError("Informe um endereço de site válido.")
            value = value.strip()
            try:
                parsed = urlsplit(value)
                valid = parsed.scheme.lower() in {"http", "https"} and bool(parsed.hostname)
            except ValueError:
                valid = False
            if not valid or any(ch.isspace() for ch in value):
                raise ValueError("Informe um endereço começando com http:// ou https://.")
            result.append({"type": kind, "value": value})
        elif kind == "app":
            if not isinstance(value, str):
                raise ValueError("Escolha um aplicativo.")
            value = value.strip()
            if not value or len(value) > 1024 or not (os.path.isabs(value) or ntpath.isabs(value)):
                raise ValueError("Escolha o arquivo completo do aplicativo.")
            result.append({"type": kind, "value": value})
        elif kind == "text":
            if not isinstance(value, str) or not value or len(value) > MAX_TEXT_LENGTH:
                raise ValueError("O texto deve ter de 1 a 1000 caracteres.")
            result.append({"type": kind, "value": value})
        else:
            raise ValueError("Tipo de etapa não reconhecido.")
    return result


def _open_app(path):
    if sys.platform == "win32":
        os.startfile(path)  # type: ignore[attr-defined]
    elif sys.platform == "darwin":
        subprocess.Popen(["open", path], close_fds=True)
    else:
        subprocess.Popen([path], close_fds=True)


def _open_url(url):
    if not webbrowser.open(url, new=2):
        raise RuntimeError("Não foi possível abrir o navegador.")


def _type_text(text):
    if sys.platform != "win32":
        raise RuntimeError("Digitação de texto está disponível no Windows.")
    import ctypes
    from core.key_simulator import INPUT, INPUT_KEYBOARD, KEYEVENTF_KEYUP, SendInput
    # Send UTF-16 code units; this keeps accented characters and emoji intact
    # without reading or replacing the user's clipboard.
    encoded = text.encode("utf-16-le")
    inputs = []
    for i in range(0, len(encoded), 2):
        unit = int.from_bytes(encoded[i:i + 2], "little")
        for flags in (0x0004, 0x0004 | KEYEVENTF_KEYUP):  # KEYEVENTF_UNICODE
            inp = INPUT()
            inp.type = INPUT_KEYBOARD
            inp.union.ki.wScan = unit
            inp.union.ki.dwFlags = flags
            inputs.append(inp)
    if inputs:
        batch = (INPUT * len(inputs))(*inputs)
        if SendInput(len(inputs), batch, ctypes.sizeof(INPUT)) != len(inputs):
            raise RuntimeError("O Windows não aceitou toda a digitação.")


class SmartActionRunner:
    """Run one sequence at a time; a new one cancels the previous one."""

    def __init__(self, dispatch, on_error=None, open_url=_open_url,
                 open_app=_open_app, type_text=_type_text):
        self._dispatch = dispatch
        self._on_error = on_error or (lambda _message: None)
        self._open_url = open_url
        self._open_app = open_app
        self._type_text = type_text
        self._lock = threading.Lock()
        self._cancel = None

    def start(self, steps):
        stop = threading.Event()
        with self._lock:
            if self._cancel is not None:
                self._cancel.set()
            self._cancel = stop
        thread = threading.Thread(target=self._run, args=(list(steps), stop), daemon=True,
                                  name="pulse-smart-action")
        thread.start()
        return thread

    def cancel(self):
        with self._lock:
            if self._cancel is not None:
                self._cancel.set()

    def _run(self, steps, stop):
        try:
            for step in steps:
                if stop.is_set():
                    return
                kind, value = step["type"], step["value"]
                if kind == "delay":
                    if stop.wait(value / 1000.0):
                        return
                elif kind == "action":
                    self._dispatch(value)
                elif kind == "url":
                    self._open_url(value)
                elif kind == "app":
                    self._open_app(value)
                elif kind == "text":
                    self._type_text(value)
        except Exception as exc:
            if not stop.is_set():
                self._on_error(str(exc))
        finally:
            with self._lock:
                if self._cancel is stop:
                    self._cancel = None
