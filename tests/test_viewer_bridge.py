"""Run the actual embedded-page bridge against a simulated Viewer API."""
from pathlib import Path
import json
import shutil
import subprocess

import pytest


@pytest.mark.skipif(shutil.which('node') is None, reason='Node is needed for the JavaScript bridge test')
def test_viewer_bridge_reports_ready_and_maps_pointer_coordinates():
    html = Path(__file__).resolve().parents[1] / 'ui' / 'viewer' / 'mouse3d.html'
    script = r'''
const fs = require('fs'), vm = require('vm');
const html = fs.readFileSync(process.argv[1], 'utf8');
const scripts = [...html.matchAll(/<script(?:\s[^>]*)?>([\s\S]*?)<\/script>/g)].map(x => x[1]);
const events = [], listeners = {};
const iframe = {getBoundingClientRect: () => ({left: 10, top: 20, height: 200})};
const api = {
  addEventListener: (kind, fn) => listeners[kind] = fn,
  start: () => listeners.viewerready()
};
function Sketchfab() { this.init = (uid, opts) => { if (uid !== 'e3f9cfe03c0e4aa79570cfd2402e65fd') throw Error('wrong model'); opts.success(api); }; }
const context = {console: {info: msg => events.push(msg)}, window: {devicePixelRatio: 2}, document: {getElementById: () => iframe}, Sketchfab};
vm.createContext(context); for (const script of scripts) vm.runInContext(script, context);
listeners.click({instanceID: 7, position3D: [1, 2, 3], position2D: [100, 80]});
listeners.click({position2D: [0, 0]});
process.stdout.write(JSON.stringify(events));
'''
    result = subprocess.run(['node', '-e', script, str(html)], capture_output=True, text=True, timeout=10)
    assert result.returncode == 0, result.stderr
    events = [json.loads(s.split(':', 1)[1]) for s in json.loads(result.stdout)]
    assert events == [
        {'type': 'ready'},
        {'type': 'hit', 'node': 7, 'position': [1, 2, 3], 'x': 60, 'y': 180},
    ]
