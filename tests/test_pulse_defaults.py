"""Pulse-specific defaults: safe first run and Brazilian Portuguese UI."""
from core import config
from ui.locale_manager import LocaleManager


def test_pulse_initial_preferences():
    settings = config.DEFAULT_CONFIG['settings']
    assert settings['language'] == 'pt_BR'
    assert settings['start_at_login'] is False
    assert settings['start_minimized'] is False
    assert settings['check_for_updates'] is False


def test_portuguese_profile_and_action_labels():
    locale = LocaleManager('pt_BR')
    assert locale.tr('mouse.profiles') == 'Perfis'
    assert locale.trAction('Copy (Ctrl+C)') == 'Copiar (Ctrl+C)'
    assert locale.trButton('Gesture button') == 'Botão de gesto'
