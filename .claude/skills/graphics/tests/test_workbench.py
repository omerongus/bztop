"""Tests of the art workbench. Run from anywhere:

uv run --with pytest,numpy,scipy,pillow,'shapely>=2.1' \
    pytest .claude/skills/graphics/tests
"""
import base64
import http.client
import io
import json
import sys
import threading
from pathlib import Path

import numpy as np
import pytest
from PIL import Image

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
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
    """Commands mark what they print as read: keep off the owner's notes."""
    monkeypatch.setattr(wb, 'ASKED', tmp_path / 'asked')
    monkeypatch.setattr(wb, 'NOTES', tmp_path / 'notes')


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


def test_notes_keep_their_text(tmp_path):
    notes = [{'id': 1, 'text': 'cráneo más ancho', 'done': False}]
    wb.save_notes(KEY, notes, tmp_path)
    assert wb.load_notes(KEY, tmp_path) == notes
    with pytest.raises(ValueError):
        wb.notes_path('../x', tmp_path)


def test_only_the_page_itself_may_talk_to_the_server(studio):
    wb.Handler.studio = studio
    server = wb.ThreadingHTTPServer(('127.0.0.1', 0), wb.Handler)
    server.start = KEY
    threading.Thread(target=server.serve_forever, daemon=True).start()
    port = server.server_address[1]

    def status(path, **headers):
        c = http.client.HTTPConnection('127.0.0.1', port, timeout=20)
        c.request('GET', path, headers=headers)
        r = c.getresponse()
        return r.status, json.loads(r.read())
    try:
        assert status('/setup')[0] == 200
        assert status('/setup', Host='evil.example')[0] == 403
        assert status('/setup', Origin='http://evil.example')[0] == 403
        assert status('/frame?key=nope&view=game')[0] == 400
    finally:
        server.shutdown()
        server.server_close()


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


def test_a_drawing_reaches_the_agent(studio, monkeypatch, capsys, tmp_path):
    png = io.BytesIO()
    Image.new('RGB', (3000, 100), 'red').save(png, 'png')
    monkeypatch.setattr(wb, 'NOTES', tmp_path)
    wb.add_note(studio, {
        'key': KEY, 'strokes': [[[-5, -3], [-3, -2.6], [0, -2]]],
        'values': {KNOB: 6.5},
        'reference': base64.b64encode(png.getvalue()).decode()}, tmp_path)
    wb.print_notes(KEY)
    text = capsys.readouterr().out
    assert 'weak_point(' in text and f'{KNOB} = 6.5' in text
    for kind in ('picture', 'reference'):
        path = text.split(kind + ': ')[1].splitlines()[0]
        assert max(Image.open(path).size) <= 1200
    ink = (np.array(Image.open(tmp_path / f'{KEY}-1.png')) == (255, 80, 200))
    assert ink.all(2).sum() > 50     # a line 5 units long, 4 px thick
    with pytest.raises(ValueError, match='not a picture'):
        wb.picture_from('aGVsbG8=')


def test_asking_and_waiting_for_the_answer(monkeypatch, capsys, tmp_path):
    wb.ask(KEY, 'Which?', [(f'v{i}', {KNOB: i}, Image.new('RGB', (9, 9)))
                           for i in (3, 4)])
    waiter = threading.Thread(target=wb.wait, args=(1,))
    waiter.start()
    wb.time.sleep(.5)
    questions = wb.load_questions()
    questions[0]['answer'] = {'choice': 1, 'text': 'but paler'}
    wb.save_questions(questions)
    waiter.join(5)
    assert not waiter.is_alive()
    text = capsys.readouterr().out
    assert 'answer: v4 - but paler' in text
    assert "--set 'team sac'=4 --save" in text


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


def test_a_note_sent_while_nobody_waits_is_not_missed(studio, monkeypatch,
                                                      capsys):
    """An owner's second note came between two --wait and was never printed."""
    wb.add_note(studio, {'key': KEY, 'text': 'first'})
    wb.wait(1)
    assert 'first' in capsys.readouterr().out
    wb.add_note(studio, {'key': KEY, 'text': 'second'})
    wb.wait(1)                      # ends at once
    text = capsys.readouterr().out
    assert 'second' in text and 'first' not in text
    assert not wb.tell_news()


def test_any_command_prints_unread_notes_of_any_unit(studio, monkeypatch,
                                                     capsys):
    wb.add_note(studio, {'key': 'brute', 'text': 'longer claws'})
    assert [n['read'] for n in wb.notes_for_page('brute')] == [False]
    run(monkeypatch, KEY, '--at', '-3,-2.6')
    assert 'longer claws' in capsys.readouterr().out
    assert [n['read'] for n in wb.notes_for_page('brute')] == [True]
    run(monkeypatch, KEY, '--at', '-3,-2.6')
    assert 'longer claws' not in capsys.readouterr().out
    run(monkeypatch, 'brute', '--notes')
    assert 'longer claws' in capsys.readouterr().out


def test_a_reply_is_kept_with_the_note(studio, monkeypatch, capsys):
    wb.add_note(studio, {'key': KEY, 'text': 'paler'})
    run(monkeypatch, KEY, '--reply', '1', 'Built')
    assert wb.notes_for_page(KEY)[0]['reply'] == 'Built'
    with pytest.raises(SystemExit, match='no note #7'):
        run(monkeypatch, KEY, '--reply', '7', 'Built')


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
    assert Image.open(wb.ASKED / 'question-1-0.png').n_frames == 3


def test_a_film_is_the_same_as_drawing_every_moment(studio):
    scene = wb.scenes.Scene(90, 60, grid=False)
    pool = studio.now.pools()['Brood']
    for x, key in ((22, 'skitter'), (44, 'stalker'), (68, 'gorger')):
        scene.unit(*pool[key][1:3], x, 30, 20, 'blue')
    moments = [0, .4, 1.7, 3.1]
    for moment, picture in zip(moments, scene.film(moments, 1)):
        exact = scene.render(1, seconds=moment)
        assert np.abs(picture - exact).max() < 1e-9     # rounding only
