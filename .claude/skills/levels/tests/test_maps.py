"""Small maps drawn as text, and one real one."""
import shutil
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
import maps  # noqa: E402


def drawn(text, fields=(), cell=100):
    """A map from rows of . (open) and # (closed); b and r are the bases."""
    rows = text.split()
    h, w = len(rows), len(rows[0])
    cells = ''.join(rows)

    def at(i):
        return [(i % w + .5 - w / 2) * cell, (i // w + .5 - h / 2) * cell]
    return {'area': [-w * cell / 2, -h * cell / 2, w * cell, h * cell],
            'cell': cell, 'size': [w, h], 'open': [c != '#' for c in cells],
            'height': [0] * (w * h), 'ground': [0] * (w * h), 'kinds': [''],
            'bases': [{'team': t, 'at': at(cells.index(t[0]))}
                      for t in ('blue', 'red') if t[0] in cells],
            'fields': [dict(name=f'F{i}', at=[0, 0], radius=50, worth=worth,
                            ways=ways)
                       for i, (worth, ways) in enumerate(fields)],
            'spawns': [], 'route': [at(cells.index('b')), at(
                cells.index('r'))] if 'r' in cells else []}


GATES = '''
....................
....................
.........##.........
.........##.........
b........##........r
.........##.........
.........##.........
.........##.........
....................'''


def test_every_way_is_found_with_its_width():
    found = maps.judge(drawn(GATES))['lanes']
    assert len(found) == 2
    assert found[0]['width'] >= found[1]['width']
    assert found[0]['at'][1] < 0 < found[1]['at'][1]


def test_one_way_or_none_is_a_warning():
    rows = GATES.split()
    one = '\n'.join([*rows[:-1], '#' * 20])
    assert any('Only one way' in w
               for w in maps.judge(drawn(one))['warnings'])
    wall = '\n'.join(r[:9] + '##' + r[11:] for r in rows)
    warnings = maps.judge(drawn(wall))['warnings']
    assert any('no way from one base' in w for w in warnings)
    assert any('nobody can reach' in w for w in warnings)


def test_uneven_scrap_is_a_warning_and_the_middle_is_shared():
    even = maps.judge(drawn(GATES, [(60, [300, 900]), (60, [900, 300]),
                                    (90, [600, 620])]))
    assert even['contested'] == 90 and even['sides'][0]['scrap'] == 60
    assert not [w for w in even['warnings'] if 'even' in w]
    odd = maps.judge(drawn(GATES, [(60, [300, 900])]))
    assert any('scrap nearer' in w for w in odd['warnings'])


def test_scrap_nobody_gets_to_is_a_warning():
    data = maps.judge(drawn(GATES, [(60, [300, -1])]))
    assert any('red cannot reach the scrap F0' in w for w in data['warnings'])


def test_the_mirror_image_is_through_the_middle():
    turned = drawn('b...\n##..\n..##\n...r')
    assert maps.mirrored(turned) == 0
    odd = '.' * 20 + '\n' + '.' * 5 + '#' * 5 + '.' * 10
    odd = '\n'.join([odd, *['.' * 20] * 6])
    assert maps.mirrored(drawn(odd)) > 0


@pytest.mark.skipif(not shutil.which(maps.game.GODOT), reason='needs Godot')
def test_the_maps_of_the_game_are_fair():
    names = maps.maps()
    assert names[:2] == ['map_02', 'map_01'] and 'campaign/mission_01' in names
    found = maps.judge(data := maps.scan('map_01'))
    assert found['warnings'] == [] and found['scrap'] == 520
    pytest.importorskip('PIL')
    assert maps.draw(data, found).width == 1400
    assert 'No warnings' in maps.describe('map_01', found, found)


def test_a_wrong_name_is_explained():
    with pytest.raises(ValueError, match='no map "moon"'):
        maps.scan('moon')
