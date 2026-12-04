"""Create a Pulse Windows beta from the matching official Mouser 3.7.4 build.

PyInstaller normally requires Windows to build Windows binaries. This replaces
only Pulse's Python modules and data in the matching, unmodified upstream
bundle. Run with CPython 3.12 and PyInstaller; this does not replace a Windows
runtime or hardware test. The original upstream MIT license is retained.
"""
from __future__ import annotations

import importlib.util
import hashlib
import json
import marshal
import shutil
import struct
import sys
import tempfile
import zipfile
import zlib
from pathlib import Path

from PyInstaller.archive.readers import CArchiveReader
from PyInstaller.archive.writers import CArchiveWriter

ROOT = Path(__file__).resolve().parent.parent
EXPECTED_COMMIT = '7bd6737d872beeb4d21249edbc8e32960e5b0806'
EXPECTED_ZIP_SHA256 = '9ed205a20ecafb3127cf75b4ca7fa0483cfaeb1c51525ecd8004b78573d4902a'
MODULES = {
    'core.config': 'core/config.py',
    'core.viewer_3d': 'core/viewer_3d.py',
    'ui.backend': 'ui/backend.py',
    'core.log_setup': 'core/log_setup.py',
    'core.startup': 'core/startup.py',
    'core.version': 'core/version.py',
    'ui.locale_manager': 'ui/locale_manager.py',
    'ui.locale_pt_br': 'ui/locale_pt_br.py',
}


def compiled(relative):
    path = ROOT / relative
    return marshal.dumps(compile(path.read_bytes(), relative, 'exec'))


def make_pyz(reader):
    pyz = reader.open_embedded_archive('PYZ.pyz')
    raw = Path(pyz._filename).read_bytes()
    start = pyz._start_offset
    header = raw[start:start + 17]
    if header[4:8] != importlib.util.MAGIC_NUMBER:
        raise SystemExit('A versão do Python não corresponde ao pacote original.')
    data = bytearray(header)
    toc = []
    existing = set()
    for name, (kind, offset, length) in pyz.toc.items():
        existing.add(name)
        blob = (zlib.compress(compiled(MODULES[name]), 6) if name in MODULES
                else raw[start + offset:start + offset + length])
        toc.append((name, (kind, len(data), len(blob))))
        data.extend(blob)
    for name in sorted(set(MODULES) - existing):
        blob = zlib.compress(compiled(MODULES[name]), 6)
        toc.append((name, (0, len(data), len(blob))))
        data.extend(blob)
    toc_offset = len(data)
    data.extend(marshal.dumps(toc))
    data[8:12] = struct.pack('!i', toc_offset)
    return bytes(data)


def patch_exe(exe):
    reader = CArchiveReader(str(exe))
    original = exe.read_bytes()
    original_cookie = original[reader._end_offset - reader._COOKIE_LENGTH:reader._end_offset]
    _, _, _, _, pyversion, pylib = struct.unpack(reader._COOKIE_FORMAT, original_cookie)
    if pyversion != 312 or sys.version_info[:2] != (3, 12):
        raise SystemExit('Use Python 3.12 para empacotar este binário.')
    pyz = make_pyz(reader)
    content = bytearray()
    toc = [(0, 0, 0, 0, 'o', option) for option in reader.options]
    for name, (offset, length, size, compressed, kind) in reader.toc.items():
        if name == 'main_qml':
            plain = compiled('main_qml.py')
            blob = zlib.compress(plain, 6)
            size, compressed = len(plain), 1
        elif name == 'PYZ.pyz':
            blob = pyz
            size, compressed = len(blob), 0
        else:
            blob = original[reader._start_offset + offset:reader._start_offset + offset + length]
        toc.append((len(content), len(blob), size, compressed, kind, name))
        content.extend(blob)
    toc_bytes = CArchiveWriter._serialize_toc(toc)
    cookie = struct.pack(reader._COOKIE_FORMAT, reader._COOKIE_MAGIC_PATTERN,
                         len(content) + len(toc_bytes) + reader._COOKIE_LENGTH,
                         len(content), len(toc_bytes), pyversion, pylib)
    exe.write_bytes(original[:reader._start_offset] + content + toc_bytes + cookie)
    # Verify the rebuilt archive and bytecode are readable before distribution.
    rebuilt = CArchiveReader(str(exe))
    marshal.loads(rebuilt.extract('main_qml'))
    archive = rebuilt.open_embedded_archive('PYZ.pyz')
    for name in MODULES:
        archive.extract(name)


def patch_windows_icon(exe):
    """Replace matching PE icon resources in place without disturbing PYZ data."""
    import pefile
    data = bytearray(exe.read_bytes())
    pe = pefile.PE(data=bytes(data))
    entries = pe.DIRECTORY_ENTRY_RESOURCE.entries
    icon_type = next(e for e in entries if e.id == 3)
    group_type = next(e for e in entries if e.id == 14)
    icon_resources = {e.id: e.directory.entries[0].data.struct for e in icon_type.directory.entries}
    group = group_type.directory.entries[0].directory.entries[0].data.struct
    group_offset = pe.get_offset_from_rva(group.OffsetToData)
    _, kind, count = struct.unpack_from('<HHH', data, group_offset)
    ico = (ROOT / 'images/logo.ico').read_bytes()
    _, ico_kind, ico_count = struct.unpack_from('<HHH', ico, 0)
    if kind != 1 or ico_kind != 1 or count != ico_count:
        raise SystemExit('Ícones do executável não correspondem ao formato esperado.')
    for index in range(count):
        offset = group_offset + 6 + 14 * index
        gw, gh, _, _, _, gbpp, _, resource_id = struct.unpack_from('<BBBBHHIH', data, offset)
        iw, ih, _, _, _, ibpp, size, start = struct.unpack_from('<BBBBHHII', ico, 6 + 16 * index)
        resource = icon_resources[resource_id]
        if (gw, gh, gbpp) != (iw, ih, ibpp) or size > resource.Size:
            raise SystemExit('O ícone do Pulse não cabe nos recursos do executável.')
        data_offset = pe.get_offset_from_rva(resource.OffsetToData)
        data[data_offset:data_offset + resource.Size] = ico[start:start + size] + bytes(resource.Size - size)
        struct.pack_into('<I', data, resource.get_field_absolute_offset('Size'), size)
        struct.pack_into('<I', data, offset + 8, size)
    # The PE checksum does not cover the PyInstaller package independently;
    # recompute it after edits while preserving the appended archive.
    updated = pefile.PE(data=bytes(data))
    struct.pack_into('<I', data, updated.OPTIONAL_HEADER.get_field_absolute_offset('CheckSum'), updated.generate_checksum())
    exe.write_bytes(data)
    CArchiveReader(str(exe)).open_embedded_archive('PYZ.pyz')


def install_webengine(internal, wheels):
    # Only use wheels that match the Qt runtime in the official base build.
    engine = wheels / 'pyside6_webengine-6.12.0.140-cp310-abi3-win_amd64.whl'
    addons = wheels / 'pyside6_addons-6.12.0-cp310-abi3-win_amd64.whl'
    wanted_addons = {'PySide6/Qt6Positioning.dll', 'PySide6/Qt6WebChannel.dll',
                     'PySide6/Qt6WebChannelQuick.dll'}
    found = set()
    for wheel in (engine, addons):
        with zipfile.ZipFile(wheel) as z:
            for name in z.namelist():
                is_engine_file = (
                    name in {'PySide6/Qt6WebEngineCore.dll', 'PySide6/Qt6WebEngineQuick.dll',
                             'PySide6/Qt6WebEngineQuickDelegatesQml.dll', 'PySide6/QtWebEngineProcess.exe',
                             'PySide6/QtWebEngineCore.pyd', 'PySide6/QtWebEngineQuick.pyd'}
                    or name.startswith('PySide6/qml/QtWebEngine/')
                    or (name.startswith('PySide6/resources/') and '.debug.' not in name
                        and not name.endswith('.debug.bin'))
                    or name in {'PySide6/translations/qtwebengine_locales/pt-BR.pak',
                                'PySide6/translations/qtwebengine_locales/en-US.pak'}
                )
                if name.endswith('/') or not (is_engine_file if wheel == engine else name in wanted_addons):
                    continue
                destination = internal / name
                destination.parent.mkdir(parents=True, exist_ok=True)
                with z.open(name) as src, destination.open('wb') as dst:
                    shutil.copyfileobj(src, dst)
                found.add(name)
    required = wanted_addons | {'PySide6/Qt6WebEngineCore.dll', 'PySide6/Qt6WebEngineQuick.dll',
              'PySide6/QtWebEngineQuick.pyd', 'PySide6/QtWebEngineProcess.exe',
              'PySide6/qml/QtWebEngine/qmldir', 'PySide6/resources/qtwebengine_resources.pak'}
    if required - found:
        raise SystemExit(f'Componentes Qt ausentes: {sorted(required - found)}')
    (internal / 'PySide6/qt.conf').write_text('[Paths]\nPrefix = .\n', encoding='utf-8')


def main():
    if len(sys.argv) != 4:
        raise SystemExit('Uso: python tools/package_pulse_windows.py pacote-original.zip pasta-de-saida pasta-dos-wheels')
    source = Path(sys.argv[1]).resolve()
    output = Path(sys.argv[2]).resolve()
    wheels = Path(sys.argv[3]).resolve()
    if output.exists():
        raise SystemExit(f'A pasta de saída já existe: {output}')
    with source.open('rb') as stream:
        digest = hashlib.file_digest(stream, 'sha256').hexdigest()
    if digest != EXPECTED_ZIP_SHA256:
        raise SystemExit('O SHA-256 do pacote original não corresponde à versão oficial esperada.')
    with tempfile.TemporaryDirectory() as temp:
        with zipfile.ZipFile(source) as archive:
            for item in archive.infolist():
                path = Path(item.filename)
                if path.is_absolute() or '..' in path.parts:
                    raise SystemExit('Caminho inválido no pacote original.')
            archive.extractall(temp)
        upstream = Path(temp) / 'Mouser'
        build = json.loads((upstream / '_internal/mouser_build_info.json').read_text())
        if build.get('commit') != EXPECTED_COMMIT or build.get('version') != '3.7.4':
            raise SystemExit('O pacote original não corresponde à revisão esperada.')
        shutil.copytree(upstream, output)
    exe = output / 'Mouser.exe'
    patch_exe(exe)
    patch_windows_icon(exe)
    exe.rename(output / 'Pulse.exe')
    internal = output / '_internal'
    shutil.copytree(ROOT / 'ui/qml', internal / 'ui/qml', dirs_exist_ok=True)
    shutil.copytree(ROOT / 'ui/viewer', internal / 'ui/viewer', dirs_exist_ok=True)
    shutil.copy2(ROOT / 'images/icons/pulse-mark.svg', internal / 'images/icons/pulse-mark.svg')
    install_webengine(internal, wheels)
    for name in ('logo_icon.png', 'logo.ico'):
        shutil.copy2(ROOT / 'images' / name, internal / 'images' / name)
    (internal / 'mouser_build_info.json').write_text(json.dumps({
        'version': '0.2.0', 'commit': EXPECTED_COMMIT, 'dirty': True,
    }), encoding='utf-8')
    shutil.copy2(ROOT / 'LICENSE', output / 'LICENSE-Mouser.txt')
    shutil.copy2(ROOT / 'LEIA-ME-PULSE.txt', output / 'LEIA-ME.txt')
    print(f'Pacote criado: {output}')


if __name__ == '__main__':
    main()
