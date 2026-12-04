from core.viewer_3d import clean_hit, match_hit


def hit(node, x, y=0, z=0):
    return {'node': node, 'position': [x, y, z]}


def test_validate_untrusted_viewer_data():
    assert clean_hit({'node': 1, 'position': [float('nan'), 0, 0]}) is None
    assert clean_hit({'node': -1, 'position': [0, 0, 0]}) is None
    assert clean_hit({'node': 1, 'position': [1, 2]}) is None


def test_requires_calibration_and_matching_node():
    assert match_hit(hit(1, 0), {'middle': hit(1, 0)}) == ''
    points = {'middle': hit(1, 0), 'gesture': hit(2, 10)}
    assert match_hit(hit(1, 0.2), points) == 'middle'
    assert match_hit(hit(99, 0), points) == ''
    assert match_hit(hit(1, 1000), points) == ''


def test_shared_mesh_requires_a_close_hit():
    points = {'middle': hit(3, 0), 'gesture': hit(3, 10)}
    assert match_hit(hit(3, 1), points) == 'middle'
    assert match_hit(hit(3, 9), points) == 'gesture'
    assert match_hit(hit(3, 5), points) == ''
    assert match_hit(hit(3, 1000), points) == ''
