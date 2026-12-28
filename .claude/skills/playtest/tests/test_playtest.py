"""Tests of the playtest tool. The ones named test_game_* start the game.

uv run --with pytest pytest .claude/skills/playtest/tests
"""
import json
import subprocess
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
import playtest  # noqa: E402

MOMENT = {'kind': 'moment', 'file': '00000', 'time': 61.25,
          'size': [1280, 720], 'shown': [0, 0, 200, 100], 'units': [
              ['Brute', 'red', .5, .5, 100, -20, .4, 'attack'],
              ['Scout', 'blue', .52, .5, 130, -20, 1, ''],
              ['Sentry', 'blue', .9, .9, 900, 700, 1, '']]}
LOG = '\n'.join([
    'Godot Engine', 'PLAY ' + json.dumps(MOMENT),
    'PLAY {"kind":"lost","time":3.2,"text":"Scout (blue)","at":[1,2]}',
    'SCRIPT ERROR: Bad thing', 'SCRIPT ERROR: Bad thing', 'PROBE 42',
    'PLAY {"kind":"done","time":70}'])


@pytest.fixture(autouse=True)
def own_folder(monkeypatch, tmp_path):
    monkeypatch.setattr(playtest.places, 'LOCAL', tmp_path)


@pytest.fixture
def saved():
    folder = playtest.plays() / '20260101-0000-00'
    folder.mkdir()
    p = dict(playtest.report(LOG), id=folder.name, situation='menu',
             title='T', options=playtest.DEFAULTS, fps=15, commit='c')
    playtest.places.write(folder / 'play.json', p)
    return p


def test_every_map_and_mission_is_offered():
    found = playtest.situations()
    assert {'skirmish:map_01', 'battle:map_02', 'endless', 'mission:4',
            'tutorial:1', 'menu'} <= set(found)
    for s in found.values():
        path = playtest.places.ROOT / s['scene'].removeprefix('res://')
        assert path.exists(), s
        assert not s['title'].endswith(': '), s


def test_armies():
    assert {'brute', 'light_tank'} <= set(playtest.units())
    assert playtest.army('2 brute + scout, brute') == {'brute': 3, 'scout': 1}
    assert playtest.army('') == {}
    with pytest.raises(ValueError, match='no unit.*light_tank'):
        playtest.army('5 dragons')


@pytest.mark.parametrize('situation, options, words', [
    ('nowhere', {}, 'skirmish:map_01'),
    ('menu', {'seconds': 500}, 'up to'),
    ('menu', {'camera': 'x'}, 'action'),
    ('menu', {'script': '/no.gd'}, 'no script')])
def test_wrong_wishes_are_explained(situation, options, words):
    with pytest.raises(ValueError, match=words):
        playtest.plan(situation, options)


def test_the_report_sorts_what_the_game_printed(saved):
    assert len(saved['moments']) == 1
    assert [e['text'] for e in saved['events']] == ['Scout (blue)']
    assert saved['errors'] == ['SCRIPT ERROR: Bad thing (2x)']
    assert saved['printed'] == ['PROBE 42']
    text = playtest.describe(saved)
    assert 'Bad thing' in text and 'PROBE 42' in text
    assert playtest.report('', 139)['errors'] == ['The game ended with code '
                                                  '139']


def test_a_spot_names_the_units_there(saved):
    text = playtest.at(saved['id'], 0, .5, .5)['text']
    assert text.index('Brute, red, at (100, -20), health 40%, attack') < \
        text.index('Scout, blue')
    assert 'map point (100, 50)' in text
    assert 'Sentry' not in text and 'match time 61.2 s' in text
    assert 'No unit' in playtest.at(saved['id'], 0, .1, .1)['text']
    with pytest.raises(ValueError, match='no play'):
        playtest.load('../../x')


def test_game_a_person_marks_a_moment(tmp_path):
    """On a virtual screen, with a script in place of the person."""
    script = tmp_path / 'person.gd'
    script.write_text("""extends Node
func _ready() -> void:
	for i in 2:
		await get_tree().create_timer(1.0).timeout
		var key := InputEventKey.new()
		key.keycode = KEY_F9
		key.pressed = true
		Input.parse_input_event(key)
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()
""")
    code = f"""import sys
sys.path.insert(0, {str(Path(playtest.__file__).parent)!r})
import playtest
from pathlib import Path
playtest.places.LOCAL = Path({str(tmp_path)!r})
o = {{'script': {str(script)!r}, 'red': '1 brute'}}
process, folder = playtest.window('skirmish:map_01', o)
p = playtest.finish(folder, 'skirmish:map_01', o, process.wait(120))
"""
    subprocess.run(['xvfb-run', '-a', '-s', '-screen 0 1280x720x24',
                    sys.executable, '-c', code], check=True)
    p, = playtest.saved()
    p = playtest.load(p['id'])
    assert p['by_hand'] and p['errors'] == [] and len(p['moments']) == 2
    assert (playtest.plays() / p['id'] / '00001.jpg').exists()
    assert playtest.at(p['id'], 1, .5, .5)


def test_game_records_a_battle(tmp_path):
    script = tmp_path / 'probe.gd'
    script.write_text('extends Node\nfunc _ready() -> void:\n'
                      '\tprint("PROBE ", get_tree().get_nodes_in_group('
                      '"units").size() >= 4)\n')
    p = playtest.play('battle:map_01', {
        'blue': '1 light_tank', 'red': '3 skitter', 'seconds': 1,
        'from': 1, 'script': str(script)})
    assert p['errors'] == [] and p['printed'] == ['PROBE true']
    assert len(p['moments']) == 15
    names = {u[0] for m in p['moments'] for u in m['units']}
    assert {'Light Tank', 'Skitter'} <= names
    folder = playtest.plays() / p['id']
    assert (folder / 'sheet.png').stat().st_size > 50_000
    seconds = subprocess.run(
        ['ffprobe', '-v', 'error', '-show_entries', 'format=duration',
         '-of', 'csv=p=0', folder / 'clip.mp4'],
        capture_output=True, text=True).stdout
    assert abs(float(seconds) - 1) < .1
    u = p['moments'][0]['units'][0]
    marked = playtest.mark(p['id'], 0, u[2], u[3])
    assert u[0] in marked['text']
    assert (playtest.places.files() / marked['picture']).exists()
