"""How matches are measured, and two short real ones."""
import shutil
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
import matches  # noqa: E402

needs_godot = pytest.mark.skipif(not shutil.which(matches.game.GODOT),
                                 reason='needs Godot')


def match(worth, losses=(), winner='blue', **more):
    """worth: (blue, red) every 5 seconds."""
    return {'map': 'map_01', 'seed': 1, 'winner': winner,
            'seconds': 5.0 * len(worth), 'losses': list(losses), 'stuck': [],
            'built': {'blue': {'Scout': 2}, 'red': {'Scout': 1}},
            'lost': {'blue': {}, 'red': {'Scout': 1}},
            'samples': [{'time': 5.0 * i, 'on_map': 100 - i, 'blue': {
                'worth': b, 'bank': 10, 'gathered': 0}, 'red': {
                'worth': r, 'bank': 30, 'gathered': 0}}
                for i, (b, r) in enumerate(worth)], **more}


def test_a_small_difference_is_no_lead():
    assert matches.leads(match([(100, 100), (110, 100), (200, 100),
                                (100, 200)])) == [0, 0, 1, -1]


def test_a_match_that_turned():
    m = matches.measure(match([(100, 200), (100, 200), (100, 200),
                               (300, 100)]))
    assert m['lead changes'] == 1 and m['comeback'] == 1
    assert m['decided at'] == .75


def test_a_match_that_was_never_open():
    m = matches.measure(match([(200, 100)] * 4))
    assert m['decided at'] == 0 and m['comeback'] == 0


def test_quiet_time_counts_from_loss_to_loss():
    worth = [(100, 100)] * 60                   # 300 s
    m = matches.measure(match(worth, [[30, 'red', 'Scout', 0, 0],
                                      [50, 'red', 'Scout', 0, 0]]))
    assert m['first loss'] == .5
    assert m['longest quiet'] == pytest.approx(250 / 60)
    assert m['quiet share'] == pytest.approx(250 / 300)


def test_a_match_without_losses_is_all_quiet():
    m = matches.measure(match([(100, 100)] * 60))
    assert m['longest quiet'] == 5 and m['losses per minute'] == 0


def test_chance_is_that_of_a_coin():
    assert matches.chance(5, 10) == 1
    assert matches.chance(10, 10) == pytest.approx(2 / 1024)
    assert matches.chance(0, 0) == 1


def test_the_report_has_every_part():
    odd = match([(1, 2)] * 9, stuck=[[5.0, 'red', 'Harvester', 1, 2,
                                      'seek , load 0']])
    run = {'changes': {'scout.max_speed': 300}, 'matches': [odd]}
    text = matches.describe(run, run)
    for part in ('scout.max_speed=300', 'The Crossing', 'before', 'Scout',
                 'red Harvester at (1, 2)', 'Never built'):
        assert part in text
    assert 'minutes' in matches.describe(run)
    assert 'blue winner' in matches.tell(odd)


@needs_godot
def test_real_matches_give_all_the_numbers():
    a, b = matches.play(['map_01'], 2, minutes=1.5)
    assert 85 < a['seconds'] < 95 and not a['winner']
    assert a['samples'][-1]['blue']['gathered'] > 0
    assert a['built']['red'] and a['samples'] != b['samples']


@needs_godot
def test_a_wrong_number_is_explained():
    with pytest.raises(ValueError, match='no number "scout.wings"'):
        matches.play(['map_01'], 1, {'scout.wings': 2}, minutes=.1)
