"""What the campaign tool says about missions, and one mission really played."""
import copy
import shutil
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
import campaign  # noqa: E402

needs_godot = pytest.mark.skipif(not shutil.which(campaign.game.GODOT),
                                 reason='needs Godot')
STEP = {'text': 'VARGA: Go.', 'keys': '', 'goal': 'reach', 'goal_arg': '',
        'goal_count': 0, 'marker': '', 'action': '', 'action_count': 0,
        'action_marker': '', 'action_arg': '', 'action_target': '',
        'build': '', 'time_limit': 0, 'time_up': ''}


def step(**what):
    return {**STEP, **what}


def world(*missions):
    """A campaign; every mission is a list of steps."""
    return {'title': 'T', 'goals': [], 'actions': [],
            'enemies': {'skitter': {'name': 'Skitter', 'worth': 12},
                        'brute': {'name': 'Brute', 'worth': 54}},
            'builds': {'Scout': 20, 'Factory': 80},
            'missions': [{
                'file': f'm{i}', 'path': f'res://m{i}.tres', 'listed': True,
                'title': f'M{i}', 'briefing': 'B.', 'scrap': 10, 'map': 'x',
                'outro': 'MIREK: Bye.', 'losses': {'Scout': 'MIREK: Oh.'},
                'kills': {}, 'fatal': {}, 'time_limit': 0,
                'time_up': 'Too late.', 'steps': steps}
                for i, steps in enumerate(missions, 1)]}


def texts(data):
    return [t for _, _, t in campaign.warnings(data)]


def test_words_are_counted_without_who_speaks():
    assert campaign.words('VARGA: One two. MIREK: Three') == 3


def test_a_wave_is_worth_its_units():
    s = step(action='spawn_wave', action_arg='skitter, skitter,brute')
    assert campaign.threat(s, world()) == 12 + 12 + 54
    assert campaign.threat(step(action_arg='brute'), world()) == 0


def test_long_text_needs_its_time():
    long = 'A ' * 20                            # 8 s at 2.5 words a second
    assert texts(world([step(goal='read', goal_count=7, text=long)]))
    assert not texts(world([step(goal='read', goal_count=8, text=long)]))
    assert not texts(world([step(text=long)]))  # it stays until it is done


def test_a_goal_that_may_not_be_built_is_found():
    asks = step(goal='own', goal_arg='Factory', goal_count=1)
    assert texts(world([step(build='Scout'), asks])) == [
        'it asks for Factory, but the player may only build Scout']
    assert not texts(world([step(build='Scout|Factory'), asks]))
    assert not texts(world([asks]))


def test_waiting_three_times_in_a_row_is_found_once():
    wait = step(goal='survive', goal_count=10)
    assert texts(world([wait] * 5)) == ['three steps in a row with nothing '
                                        'to do']
    assert not texts(world([wait, wait, step(), wait]))


def test_a_mission_without_anything_new_is_found():
    first, wave = [step()], step(action='spawn_wave', action_arg='brute')
    data = world(first, first, [step(), wave])
    assert texts(data) == ['nothing in it is new']
    assert ('enemy', 'Brute') in campaign.news(data)[2]


def test_a_mission_is_chosen_by_number_or_file():
    data = world([step()], [step()])
    assert campaign.pick(data, ['2'])[0]['file'] == 'm2'
    assert campaign.pick(data, ['m1'])[0]['file'] == 'm1'
    assert len(campaign.pick(data, [])) == 2
    with pytest.raises(ValueError, match='Missions: 1 m1, 2 m2'):
        campaign.pick(data, ['9'])


def one(file='m1', base=1.0, tank=1.0, **more):
    """A play of the bot: two steps, 10 s and 90 s."""
    return {'file': file, 'seconds': 100.0, 'won': True, 'lost': False,
            'stopped_at': 2, 'steps': [{'began': 0.0}, {'began': 10.0},
                                       {'began': 100.0}],
            'samples': [{'base': base, 'tank': tank, 'bank': 5, 'army': 0,
                         'enemies': 0}],
            'losses': [], 'kills': [[30.0, 'Skitter', 12]], 'pilot_lost': 0,
            'skipped': [], 'errors': [],
            'asked': [{'goal': 'read', 'goal_arg': '', 'text': ''}] * 2,
            **more}


def test_time_of_steps_and_quiet():
    assert campaign.step_times(one()) == [10, 90]
    assert campaign.quiet(one()) == 70


def test_what_the_plays_say():
    safe = campaign.verdicts([one()])
    assert any('in danger' in x for x in safe)
    assert any('step 2 is 90 %' in x for x in safe)
    hurt = campaign.verdicts([one(tank=.2)])
    assert not any('in danger' in x for x in hurt)
    lost = campaign.verdicts([one(), one(won=False, lost=True, stopped_at=1)])
    assert 'm1: the bot loses in step 2, 1 of 2 times' in lost
    assert any('hangs' in x for x in campaign.verdicts(
        [one(won=False, stopped_at=0)]))
    assert any('skipped' in x for x in campaign.verdicts([one(skipped=[1])]))


def test_a_loss_says_its_reason():
    lost = one(won=False, lost=True, stopped_at=1, reason='Too late.')
    other = {**lost, 'reason': 'You died.'}
    said = campaign.verdicts([lost, lost, other])
    assert 'm1: the bot loses in step 2, 2 of 3 times: Too late.' in said
    assert 'm1: the bot loses in step 2, 1 of 3 times: You died.' in said


def test_a_mission_without_a_base_has_no_health_of_it():
    alone = one(base=None)
    assert 'lowest health of the base' not in campaign.middle([alone])
    assert any('in danger' in x for x in campaign.verdicts([alone]))
    assert campaign.results_text({'plays': [alone]}, {'plays': [one()]})


def test_the_ways_to_lose_are_shown():
    data = world([step(), step(time_limit=30.0)])
    (mission,) = data['missions']
    assert campaign.ways_to_lose(mission) == [('30 s for step 2',
                                               'Too late.')]
    mission.update(fatal={'Harvester': 'Mirek is dead.'}, time_limit=300.0)
    assert 'Lost: Harvester dies: Mirek is dead.' in campaign.steps_text(
        mission, data)
    assert '(Mission failed: Mirek is dead.)' in campaign.story([mission])


def test_a_cheaper_mission_after_a_dear_one_is_found():
    dear = one(losses=[[50.0, 'Factory', 80]])
    assert any('costs less' in x for x in campaign.verdicts(
        [dear, one('m2')]))
    assert not any('costs less' in x for x in campaign.verdicts(
        [one(), {**copy.deepcopy(dear), 'file': 'm2'}]))


@needs_godot
def test_a_real_mission_is_read_and_played():
    data = campaign.read()
    assert data['missions'][0]['steps'] and data['enemies']['skitter']['worth']
    plays = campaign.play(data['missions'][:1], seeds=2)
    assert [p['won'] for p in plays] == [True, True]
    assert not any(p['errors'] or p['skipped'] for p in plays)
    assert campaign.results_text({'plays': plays}, {'plays': plays})


@needs_godot
def test_a_step_the_bot_cannot_do_is_skipped(tmp_path):
    """The bot goes on, and says so."""
    folder = campaign.game.ROOT / 'campaign/missions'
    text = (folder / 'mission_01_silent_survey.tres').read_text()
    assert 'goal = &"reach"' in text
    trial = tmp_path / 'trial.tres'
    trial.write_text(text.replace('goal = &"reach"', 'goal = &"steal"'))
    first = dict(campaign.read()['missions'][0], path=str(trial))
    (play,) = campaign.play([first], seeds=1)
    assert play['skipped'] == [1] and play['won']


@needs_godot
def test_missions_without_a_foundry_are_won_and_lost(tmp_path):
    """The bot drives the tank there too, and says why it lost."""
    root = campaign.game.ROOT
    # Mission 1 without the base and the Harvester.
    parts = (root / 'world/campaign/mission_01.tscn').read_text().split(
        '\n[node ')
    alone = [p for p in parts if not p.startswith(
        ('name="BlueFoundry"', 'name="BlueHarvester1"'))]
    assert len(alone) == len(parts) - 2
    (tmp_path / 'alone.tscn').write_text('\n[node '.join(alone))

    def mission(name, enemies, fields=''):
        path = tmp_path / f'{name}.tres'
        path.write_text(f'''[gd_resource type="Resource" format=3]
[ext_resource type="Script" path="res://tutorial/tutorial_mission.gd" id="m"]
[ext_resource type="Script" path="res://tutorial/tutorial_step.gd" id="s"]
[sub_resource type="Resource" id="1"]
script = ExtResource("s")
goal = &"reach"
marker = "NorthField"
[sub_resource type="Resource" id="2"]
script = ExtResource("s")
goal = &"targets_destroyed"
action = &"spawn_wave"
action_arg = "{enemies}"
action_marker = "Ambush"
[resource]
script = ExtResource("m")
map = "{tmp_path / 'alone.tscn'}"
fatal = {{"player": "You were alone."}}
{fields}
steps = Array[ExtResource("s")]([SubResource("1"), SubResource("2")])
''')
        return {'file': name, 'path': str(path), 'title': name,
                'steps': [step(), step(goal='targets_destroyed')]}

    campaign.game.refresh_copy()
    won, killed, late = campaign.play([
        mission('won', 'skitter,skitter'),
        mission('killed', ','.join(['brute'] * 8)),
        mission('late', 'skitter', 'time_limit = 3.0\ntime_up = "Late."')],
        seeds=1)
    assert won['won'] and won['kills'] and not won['errors']
    assert killed['lost'] and killed['reason'] == 'You were alone.'
    assert not killed['errors']
    assert late['lost'] and late['reason'] == 'Late.'
    assert won['samples'][0]['base'] is None
    assert 'You were alone.' in campaign.results_text({'plays': [killed]})
