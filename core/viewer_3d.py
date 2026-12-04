"""Validate and match user-calibrated Sketchfab hit coordinates.

The viewer only selects a control. It never changes a mapping by itself.
Coordinates are model-space world positions reported by Sketchfab's Viewer API.
"""
from __future__ import annotations

import math

BUTTONS = frozenset({'middle', 'gesture', 'xbutton1', 'xbutton2', 'hscroll_left', 'mode_shift'})


def clean_hit(hit):
    if not isinstance(hit, dict):
        return None
    coords = hit.get('position')
    if not isinstance(coords, (list, tuple)) or len(coords) != 3:
        return None
    try:
        values = [float(x) for x in coords]
        node = int(hit.get('node'))
    except (TypeError, ValueError, OverflowError):
        return None
    if node < 1 or not all(math.isfinite(x) and abs(x) < 1e8 for x in values):
        return None
    return {'position': values, 'node': node}


def match_hit(hit, points):
    """Return a calibrated button key; never select an uncalibrated button."""
    hit = clean_hit(hit)
    if not hit or not isinstance(points, dict):
        return ''
    valid = {key: point for key, raw in points.items()
             if key in BUTTONS and (point := clean_hit(raw))}
    if len(valid) < 2:
        return ''
    candidates = [(key, value) for key, value in valid.items() if value['node'] == hit['node']]
    if not candidates:
        return ''
    def distance(a, b):
        return math.dist(a['position'], b['position'])
    key, closest = min(candidates, key=lambda item: distance(hit, item[1]))
    # Use all other points to bound the clickable region, even if the mesh
    # happens to contain multiple controls. Do not select distant surface hits.
    nearest_other = min(distance(closest, point) for other, point in valid.items() if other != key)
    if nearest_other <= 1e-9:
        return ''
    return key if distance(hit, closest) <= nearest_other * 0.45 else ''
