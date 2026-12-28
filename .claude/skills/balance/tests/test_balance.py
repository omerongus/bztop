"""Tests of the balance tool. Run from anywhere:

uv run --with pytest pytest .claude/skills/balance/tests

The tests named test_game_* start Godot (a few seconds each); leave them out
with -k 'not game'.
"""
import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
import balance  # noqa: E402
import fights  # noqa: E402
import places  # noqa: E402
import talk  # noqa: E402

UNITS = {'small': {'scrap_value': 40}, 'big': {'scrap_value': 90},
         'huge': {'scrap_value': 130}}


@pytest.fixture(autouse=True)
def own_folders(monkeypatch, tmp_path):
    """Keep off the owner's notes and the saved runs."""
    monkeypatch.setattr(places, 'TALK', tmp_path / 'talk.json')
    monkeypatch.setattr(places, 'LOCAL', tmp_path / 'local')
    monkeypatch.setattr(fights, 'RUNS', tmp_path / 'runs')


# --- Armies -----------------------------------------------------------------

@pytest.mark.parametrize('a, b', [(20, 50), (40, 90), (130, 90), (80, 90),
                                  (130, 70), (40, 40)])
def test_equal_scrap_is_equal(a, b):
    n, m = fights.even_counts(a, b)
    assert min(n * a, m * b) >= fights.SCRAP
    # 5 %: rounding each side alone is off by up to 20 %
    assert abs(n * a - m * b) / min(n * a, m * b) <= .05


def test_very_expensive_units_still_get_an_army():
    assert fights.even_counts(2000, 100) == (1, 20)


def test_armies_fill_in_the_missing_side():
    assert fights.armies('3 big + 2 small', 'small', UNITS) == (
        {'big': 3, 'small': 2}, {'small': 9})
    assert fights.armies('huge', '4 big', UNITS) == ({'huge': 3}, {'big': 4})


@pytest.mark.parametrize('text', ['', 'nobody', '0 big', '-1 big',
                                  'big + small', '2 big +'])
def test_wrong_armies_are_explained(text):
    with pytest.raises(ValueError):
        fights.parse_army(text, UNITS)


# --- Measurements -----------------------------------------------------------

def round_of(left_a, left_b):
    return {'left_a': left_a, 'left_b': left_b, 'seconds': 5, 'first_hit': 1,
            'alive_a': 1, 'alive_b': 0, 'dealt_a': {'big': 10}, 'dealt_b': {}}


def test_score_goes_from_wiped_out_to_untouched():
    assert fights.summary([round_of(1, 0)])['score'] == 1
    assert fights.summary([round_of(0, 1)])['score'] == -1
    s = fights.summary([round_of(1, 0), round_of(0, 1)])
    assert (s['score'], s['error'], s['won_a']) == (0, 1, 1)


def test_sides_swap_with_the_same_seed():
    r = fights.rounds({'big': 1}, {'small': 2}, 4)
    assert [(x['seed'] - fights.FIRST_SEED, x['swap']) for x in r] == [
        (0, False), (0, True), (1, False), (1, True)]


def test_crossing_is_where_the_fight_is_even():
    assert fights.crossing([(2, -.5), (4, -.1), (6, .3)]) == 4.5
    assert fights.crossing([(2, -.5), (4, -.1)]) is None


def test_only_clear_changes_are_reported():
    def run(score, error):
        return {'pairs': [{'a': 'x', 'b': 'y', 'score': score,
                           'error': error}]}
    assert balance.differences(run(.5, .05), run(.1, .05))[0][4]
    assert not balance.differences(run(.5, .3), run(.1, .3))[0][4]


def test_scores_within_the_noise_are_marked():
    assert balance.is_even({'score': .1, 'error': .06})
    assert not balance.is_even({'score': .1, 'error': .04})


# --- Files ------------------------------------------------------------------

def test_apply_writes_numbers_and_the_menu_cost(tmp_path):
    unit = tmp_path / 'data/units/tank.tres'
    menu = tmp_path / 'data/buildables/tank.tres'
    for path, text in ((unit, 'max_health = 90.0\nscrap_value = 50\n'
                              'armored = true\n'), (menu, 'cost = 50\n')):
        path.parent.mkdir(parents=True)
        path.write_text(text)
    fights.write_changes({'tank.max_health': 100, 'tank.scrap_value': 60,
                          'tank.armored': 0, 'tank.rear_damage': 1.5},
                         tmp_path)
    assert unit.read_text() == ('max_health = 100.0\nscrap_value = 60\n'
                                'armored = false\nrear_damage = 1.5\n')
    assert menu.read_text() == 'cost = 60\n'


def test_every_unit_of_every_faction_is_in_the_game():
    keys = [k for f in fights.factions().values() for k in f['units']]
    assert len(keys) == len(set(keys))
    for k in keys:
        assert (fights.ROOT / f'data/units/{k}.tres').exists()
    for g in fights.goals():
        sides = {g['a'], g['b']}
        assert g['why'] and (sides <= set(keys)
                             or sides <= set(fights.factions()))


def test_mixed_armies_have_equal_scrap():
    """Within 3 %, whatever the units cost."""
    everything = fights.factions()
    costs = {'scout': 40, 'light_tank': 50, 'rocket_tank': 80,
             'heavy_tank': 90, 'assault_tank': 130, 'artillery': 70,
             'skitter': 20, 'stalker': 40, 'brute': 90}
    known = {k: {'scrap_value': v} for k, v in costs.items()}
    for name, f in everything.items():
        for mix, shares in f['mixes'].items():
            assert abs(sum(shares.values()) - 1) < 1e-9, (name, mix)
            army = fights.filled(shares, 800, known)
            assert set(army) == set(shares)
            assert abs(fights.scrap_of(army, known) - 800) <= 24
    a, b = fights.armies('core_guard:line', 'brood:pack', known)
    assert abs(fights.scrap_of(a, known) / fights.scrap_of(b, known) - 1) < .03
    a, b = fights.armies('brood:pack', '10 light_tank', known)
    assert b == {'light_tank': 10}
    assert abs(fights.scrap_of(a, known) - 500) < 25
    with pytest.raises(ValueError, match='no mix'):
        fights.armies('brood:nothing', 'light_tank', known)


# --- The real game ----------------------------------------------------------

def test_game_same_seed_same_fight_whatever_came_before():
    fight = fights.rounds({'light_tank': 2}, {'skitter': 5}, 1)[0]
    other = fights.rounds({'brute': 1}, {'scout': 2}, 1)[0]
    fights.game.refresh_copy()
    first = fights.run([fight])[0]
    later = [f for f in fights.run([other, fight, other, fight])
             if f['id'] % 2]
    for result in later:
        assert dict(result, id=0) == first


def test_game_numbers_are_tried_without_touching_the_files():
    path = fights.ROOT / 'data/units/skitter.tres'
    before = path.read_text()
    army = {'light_tank': 1}, {'skitter': 3}
    now = fights.duel(*army, 2)[0]
    tough = fights.duel(*army, 2, {'skitter.max_health': 2000})[0]
    assert tough['score'] < now['score'] - .3
    blunt = fights.duel(*army, 2, {'cannon.damage': 0,
                                   'machine_gun.damage': 0})[0]
    assert blunt['dealt_a'] == {}
    assert path.read_text() == before


def test_game_mirror_fight_is_even():
    s = fights.duel({'light_tank': 4}, {'light_tank': 4}, 20)[0]
    assert abs(s['score']) <= 3 * s['error']


def test_game_unknown_number_is_explained():
    with pytest.raises(ValueError, match='skitter.wings'):
        fights.units({'skitter.wings': 2})


def test_game_a_question_brings_a_fight_to_watch():
    n = balance.make_question('Which?', '1 light_tank', '3 skitter', [
        'As now', 'Tough: skitter.max_health=2000'], 2)
    q = talk.find(talk.load()['questions'], n)
    show = q['options'][1]['show']
    assert show['changes'] == {'skitter.max_health': 2000}
    film = json.loads(balance.replay_file(show['replay']).read_text())
    assert len(film['roster']) == 4 and len(film['frames']) > 10
