"""Tests of the art workbench. Run from anywhere:

uv run --with pytest,numpy,scipy,pillow,'shapely>=2.1' \
    pytest .claude/skills/graphics/tests
"""
import base64
import io
import json
import sys
from pathlib import Path

import numpy as np
import pytest
from PIL import Image

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
sys.path.append(str(Path(__file__).parents[2] / 'studio/scripts'))
import modules  # noqa: E402
import places  # noqa: E402
import talk  # noqa: E402
import workbench as wb  # noqa: E402

KEY = 'skitter'
KNOB = 'skitter/team sac'


@pytest.fixture(scope='module')
def studio():
    wb.trace_parts()
    s = wb.Studio()
    s.now.reload()
    return s


@pytest.fixture(autouse=True)
def own_folders(monkeypatch, tmp_path):
    """Keeps the tests off the owner's questions and notes."""
    monkeypatch.setattr(places, 'TALK', tmp_path / 'talk.json')
    monkeypatch.setattr(places, 'LOCAL', tmp_path / 'local')
    # The module is a process of its own: it gets HOME and the environment.
    # In a job HOME is the owner's folder, where the sandbox lets nobody write.
    monkeypatch.setattr(places, 'HOME', tmp_path)
    monkeypatch.setenv('STUDIO_STAND_IN', 'yes')
    # The studio checks jobs without a network. uv has the packages of these
    # tests, but asks for news of them when its list is 10 minutes old.
    monkeypatch.setenv('UV_OFFLINE', '1')


def picture(out):
    return np.array(Image.open(io.BytesIO(base64.b64decode(out['png']))))


def test_slider_changes_the_picture_only_while_it_is_set(studio):
    plain = picture(studio.draw(KEY, 'game'))
    moved = picture(studio.draw(KEY, 'game', values={KNOB: 6.5}))
    again = picture(studio.draw(KEY, 'game'))
    assert (plain != moved).any()
    assert (plain == again).all()


def test_only_the_units_own_knobs_are_listed(studio):
    names = studio.draw(KEY, 'game')['knobs']
    assert KNOB in names
    assert all(n.startswith(KEY + '/') for n in names)


def test_before_is_drawn_by_its_own_part_list(studio, monkeypatch):
    real = wb.git

    def old_git(*args):
        out = real(*args) if args[0] != 'show' else None
        if args[0] == 'show':
            out = (wb.SFGFX / Path(args[1].split(':')[1]).name).read_bytes()
            out = out.replace(b"'skitter/team sac', 3.8", b"'x', 6.5")
        return out
    monkeypatch.setattr(wb, 'git', old_git)
    now = picture(studio.draw(KEY, 'game'))
    before = picture(studio.draw(KEY, 'game', ref='HEAD'))
    assert (now != before).any()
    assert (picture(studio.draw(KEY, 'game')) == now).all()


def test_unknown_unit_and_commit_say_so(studio):
    with pytest.raises(ValueError, match='nothing_like_it'):
        studio.draw('nothing_like_it', 'game')
    with pytest.raises(ValueError, match='git'):
        studio.draw(KEY, 'game', ref='--not-a-commit')


@pytest.mark.parametrize('heading', [0, 90, 205])
def test_close_up_placement_matches_the_picture(studio, heading):
    """The weak point is team coloured, so blue and red differ there. At the
    dimmest moment: when bright it is white on both sides."""
    a, b = (studio.draw(KEY, 'close', team=t, heading=heading,
                        values={KNOB: 6.5}, moments=[0]) for t in ('blue', 'red'))
    place = a['place']
    part = next(p for p in reversed(studio.now.find(KEY)[1][KEY][1]().parts)
                if p['mat'] in ('team', 'tlight', 'tcoil'))
    x, y = part['shape'].centroid.coords[0]
    r = np.radians(place['heading'])
    px = place['x'] + (x * np.cos(r) - y * np.sin(r)) * place['k']
    py = place['y'] + (x * np.sin(r) + y * np.cos(r)) * place['k']
    differ = np.abs(picture(a).astype(int) - picture(b)).sum(2)
    spot = differ[int(py) - 1:int(py) + 2, int(px) - 1:int(px) + 2]
    assert spot.mean() > 60


def test_a_spot_leads_to_the_line_that_drew_it(studio):
    parts = studio.parts_at(KEY, (-3, -2.6))
    assert any('weak_point(' in p['code'] for p in parts)
    assert studio.parts_at(KEY, (500, 500)) == []


def test_saving_rewrites_only_that_number(tmp_path):
    text = "a = knob('u/one', 3, 1, 9)\nb = knob('u/one more', -2.5, -9, 9)\n"
    (tmp_path / 'brood.py').write_text(text)
    wb.save_knobs({'u/one': 4.25}, tmp_path)
    assert (tmp_path / 'brood.py').read_text() == text.replace(', 3,', ', 4.25,')
    with pytest.raises(ValueError, match='0 times'):
        wb.save_knobs({'u/missing': 1}, tmp_path)


def test_every_knob_in_the_part_lists_can_be_saved(studio, tmp_path):
    for m in wb.LISTS:
        (tmp_path / f'{m}.py').write_text((wb.SFGFX / f'{m}.py').read_text())
    for pool in studio.now.pools().values():
        for key, (_, hull, top, _) in pool.items():
            wb.knobs.seen.clear()
            hull(), top and top()
            for name, (default, lo, hi) in wb.knobs.seen.items():
                assert name.startswith(key + '/') and lo <= default <= hi
                wb.save_knobs({name: hi}, tmp_path)


def run(monkeypatch, *args):
    monkeypatch.setattr(sys, 'argv', ['workbench.py', *map(str, args)])
    return wb.main()


def test_shot_shows_and_reports_a_tried_value(monkeypatch, capsys, tmp_path):
    out = tmp_path / 'a.png'
    run(monkeypatch, KEY, '--shot', out, '--set', 'team sac=6.5')
    text = capsys.readouterr().out
    assert 'trying' not in text and 'knob: team sac = ' in text
    changed = int(text.split('% of its pixels differ')[0].split()[-1])
    assert 0 < changed < 100
    picture = np.array(Image.open(out)).astype(int)
    assert picture.shape[1] <= 1568         # larger images get shrunk
    half = picture.shape[1] // 2 - 4
    assert (picture[30:, :half] != picture[30:, -half:]).any()


def test_sweep_has_a_tile_per_value(monkeypatch, capsys, tmp_path):
    out = tmp_path / 'a.png'
    run(monkeypatch, KEY, '--shot', out, '--sweep', 'team sac=2,4,7')
    assert capsys.readouterr().out.count('team sac = ') >= 3
    assert out.exists()


def test_wrong_knobs_explain_themselves(monkeypatch):
    for bad, hint in (('teeth=3', 'It has:'), ('team sac=99', 'goes from'),
                      ('team sac=big', 'should look like')):
        with pytest.raises(SystemExit, match=hint):
            run(monkeypatch, KEY, '--shot', 'x.png', '--set', bad)


def test_what_the_owner_marks_leads_to_the_code(studio):
    text, image = wb.marked(studio, KEY, -3, -2.6, values={KNOB: 6.5},
                            strokes=[[[-5, -3], [-3, -2.6], [0, -2]]])
    assert 'weak_point(' in text and 'team sac = 6.5' in text
    assert 'spot (-3, -2.6)' in text
    ink = np.array(image) == wb.MARK
    assert ink.all(2).sum() > 50     # a line 5 units long, 4 px thick


def test_the_module_answers_the_page():
    art = modules.find()['graphics']

    def ask(method, name, data):
        status, _, body = art.ask(method, name, data)
        return status, json.loads(body)
    try:
        assert 'brute' in str(ask('GET', 'setup', {})[1]['pools'])
        out = ask('GET', 'frame', {'key': KEY, 'view': 'close'})[1]
        assert picture(out).shape[:2] == (200, 256)
        out = ask('POST', 'mark', {'key': KEY, 'x': -3, 'y': -2.6})[1]
        assert 'weak_point(' in out['text']
        assert out['picture'].endswith('.png')
        status, out = ask('GET', 'frame', {'key': 'nope', 'view': 'game'})
        assert status == 400 and 'nope' in out['error']
    finally:
        art.stop()


def test_asking_puts_pictures_and_values_on_the_page():
    wb.ask(KEY, 'Which?', [(f'v{i}', {KNOB: i}, Image.new('RGB', (9, 9)))
                           for i in (3, 4)])
    q = talk.load()['questions'][0]
    assert q['module'] == 'graphics'
    assert q['options'][1]['show'] == {'key': KEY, 'values': {KNOB: 4}}
    assert talk.picture_path(q['options'][1]['picture']).exists()


@pytest.mark.parametrize('key', ['skitter', 'stalker', 'brute', 'gorger'])
def test_team_pixels_keep_their_exact_marker(studio, key):
    """The game recolours exact marker colours; a blended one stays green.
    And the side must be plain to see. The ships have 20-36 % team colour; the
    Brute has less since the owner chose thin lines over a full crest."""
    c = wb.palette
    team = [c.ID[m] for m in (*c.TEAM_PAINT, *c.TEAM_LIT)]
    markers = [*c.MARKERS, *c.KEY_LIGHT.values()]
    _, hull, top, _ = studio.now.find(key)[1][key]
    for fn in filter(None, (hull, top)):
        p = studio.pixels(fn, wb.pixel.ART, 5)[1].at(30)
        rgba, _ = wb.pixel.frame(p, c.TEMPLATE)
        found = {tuple(map(int, v)) for v in
                 np.unique(rgba[np.isin(p.mat, team)][:, :3], axis=0)}
        assert found <= set(markers)
    _, mat = studio.measure(key)
    assert .14 <= np.isin(mat, team).sum() / (mat > 0).sum() <= .36


def test_the_glow_breathes_and_the_loop_closes(studio):
    out = Image.open(io.BytesIO(base64.b64decode(
        studio.draw(KEY, 'close', moments=[0, .25, .5, 1])['png'])))
    assert out.n_frames == 4
    frames = []
    for i in range(4):
        out.seek(i)
        frames.append(np.array(out.convert('RGB')).astype(int))
    light = [f.sum() for f in frames]
    assert light[0] < light[1] < light[2]
    assert (frames[0] == frames[3]).all()
    still = Image.open(io.BytesIO(base64.b64decode(
        studio.draw('scout', 'game', moments=[0, .5])['png'])))
    assert not getattr(still, 'is_animated', False)


def test_film_and_moving_questions(monkeypatch, capsys, tmp_path):
    out = tmp_path / 'a.png'
    run(monkeypatch, KEY, '--shot', out, '--film')
    assert not getattr(Image.open(out), 'is_animated', False)
    with pytest.raises(SystemExit, match='does not move'):
        run(monkeypatch, 'scout', '--shot', out, '--film')
    monkeypatch.setattr(wb, 'MOTION', 3)
    run(monkeypatch, KEY, '--ask', 'Like this?', '--sweep', 'team sac=3,4')
    name = talk.load()['questions'][0]['options'][0]['picture']
    assert Image.open(talk.picture_path(name)).n_frames == 3


def test_a_film_is_the_same_as_drawing_every_moment(studio):
    scene = wb.scenes.Scene(90, 60, grid=False)
    pool = studio.now.pools()['Brood']
    for x, key in ((22, 'skitter'), (44, 'stalker'), (68, 'gorger')):
        scene.unit(*pool[key][1:3], x, 30, 20, 'blue')
    moments = [0, .4, 1.7, 3.1]
    for moment, picture in zip(moments, scene.film(moments, 1)):
        exact = scene.render(1, seconds=moment)
        assert np.abs(picture - exact).max() < 1e-9     # rounding only
