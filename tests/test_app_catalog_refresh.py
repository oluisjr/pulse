"""A slow OS scan must not block readers of the previous catalog."""
import threading
from unittest.mock import patch

from core import app_catalog


def test_cached_catalog_remains_available_during_refresh():
    old = [{"id": "old", "label": "Old", "aliases": []}]
    new = [{"id": "new", "label": "New", "aliases": []}]
    started = threading.Event()
    finish = threading.Event()

    def scan():
        started.set()
        assert finish.wait(2)
        return new

    with patch.object(app_catalog, '_CATALOG_CACHE', old), patch.object(app_catalog, '_build_catalog', scan):
        worker = threading.Thread(target=lambda: app_catalog.get_app_catalog(refresh=True))
        worker.start()
        try:
            assert started.wait(1)
            assert app_catalog.get_app_catalog()[0]['id'] == 'old'
        finally:
            finish.set()
            worker.join(2)
        assert not worker.is_alive()
        assert app_catalog.get_app_catalog()[0]['id'] == 'new'
