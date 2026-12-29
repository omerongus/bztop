"""Tests of the pictures of the real game. Run from anywhere:

uv run --with pytest,numpy,scipy,pillow,'shapely>=2.1' \
    pytest .claude/skills/graphics/tests/test_screens.py
"""
import json
import re
import shutil
import sys
from pathlib import Path

import pytest
from PIL import Image

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
sys.path.append(str(Path(__file__).parents[2] / 'studio/scripts'))
import game  # noqa: E402
import modules  # noqa: E402
import places  # noqa: E402
import screens  # noqa: E402

HERE = Path(__file__).parents[1] / 'scripts'
PANEL = 'ui/hud/tank_panel.gd'


@pytest.fixture
def local(monkeypatch, tmp_path):
    monkeypatch.setattr(places, 'LOCAL', tmp_path / 'local')


@pytest.fixture
def drafts(monkeypatch, tmp_path):
    folder = tmp_path / 'drafts'
    monkeypatch.setattr(game, 'DRAFTS', folder)

    def write(name, path, text):
        file = folder / name / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text)
    return write


# --- The catalog ------------------------------------------------------------

def test_every_screen_can_be_reached():
    code = (HERE / 'screens.gd').read_text()
    states = set(re.findall(r'^func state_(\w+)', code, re.M))
    used = set()
    for key, s in screens.screens().items():
        assert s['title'] and s['group'], key
        assert (places.ROOT / s['scene'].removeprefix('res://')).exists()
        assert not s['state'] or s['state'] in states, key
        for unit in screens.army(s['blue']) | screens.army(s['red']):
            assert (places.ROOT / f'data/units/{unit}.tres').exists(), unit
        used.add(s['state'])
    assert states <= used


def test_army():
    assert screens.army('2 scout + brute') == {'scout': 2, 'brute': 1}
    assert screens.army('') == {}


# --- Pointing and cutting ---------------------------------------------------

def panel(type_, x, y, w, h, own=True, text=''):
    return dict(zip(screens.FIELDS, (type_, type_, own, f'ui/{type_}.gd', text,
                                     1, x, y, w, h)))


SHOT = {'panels': [panel('Root', 0, 0, 1, 1), panel('Tank', .1, .8, .2, .1),
                   panel('Label', .1, .8, .05, .05, False, 'HULL')],
        'units': [['Scout', 'red', .5, .5, 100, -20]]}


def test_a_spot_names_the_smallest_panel_and_its_parents():
    text, found = screens.at(SHOT, .12, .82)
    assert text == 'Label "HULL" in Tank, drawn by ui/Label.gd'
    assert found['type'] == 'Label'


def test_a_spot_on_the_field_names_the_unit():
    assert screens.at(SHOT, .51, .5) == ('Scout (red) at map 100, -20', None)
    assert 'no panel' in screens.at(SHOT, .7, .1)[0]


def test_a_panel_is_cut_where_it_was_and_is():
    moved = {'panels': [panel('Tank', .5, .8, .2, .1)]}
    assert screens.area([SHOT, moved], 'Tank') == pytest.approx(
        (.09, .79, .71, .91))
    with pytest.raises(ValueError, match='Tank'):
        screens.area([SHOT], 'Nobody')


def test_what_changed(tmp_path):
    for name, spot in (('a', None), ('b', (40, 10, 60, 20))):
        image = Image.new('RGB', (100, 50))
        if spot:
            image.paste('white', spot)
        image.save(tmp_path / f'{name}.png')
    a, b = ({'picture': tmp_path / f'{n}.png'} for n in 'ab')
    assert screens.changed(a, a) is None
    assert screens.changed(a, b) == (.4, .2, .6, .4)


# --- Versions of the game ---------------------------------------------------

def test_a_draft_lies_over_the_working_files(drafts):
    drafts('one', PANEL, 'changed')
    drafts('one', 'ui/hud/new_thing.gd', 'new')
    stamps, read = game._drafted('draft:one')
    plain, _ = game._working()
    assert read(PANEL) == b'changed' and read('ui/hud/new_thing.gd') == b'new'
    assert {n for n in stamps if stamps[n] != plain.get(n)} == {
        PANEL, 'ui/hud/new_thing.gd'}
    assert read('project.godot') == (places.ROOT / 'project.godot').read_bytes()


@pytest.mark.parametrize('name', ['nobody', '..', '../..', ''])
def test_a_missing_draft_is_explained(drafts, name):
    drafts('one', PANEL, '')
    with pytest.raises(ValueError, match='build/drafts'):
        game._drafted(f'draft:{name}')


def test_a_commit_is_read_from_git():
    stamps, read = game._committed('HEAD')
    assert PANEL in stamps and not any(n.startswith('kb/') for n in stamps)
    assert read(PANEL).decode() == game.git('show', f'HEAD:{PANEL}')
    for wrong in ('nothing_like_this', '--help'):
        with pytest.raises(ValueError):
            game._committed(wrong)


def test_the_stamp_follows_the_draft(drafts):
    drafts('one', PANEL, 'a')
    before = screens.stamp('draft:one')
    assert before != screens.stamp() and before == screens.stamp('draft:one')
    drafts('one', PANEL, 'abc')
    assert screens.stamp('draft:one') != before


# --- The real game ----------------------------------------------------------

needs_game = pytest.mark.skipif(
    not (shutil.which(game.GODOT) and shutil.which('xvfb-run')),
    reason='needs Godot and xvfb-run')


@needs_game
def test_a_draft_shows_in_the_real_game(local, drafts):
    text = (places.ROOT / PANEL).read_text()
    wide = re.sub(r'const PANEL_WIDTH := [\d.]+',
                  'const PANEL_WIDTH := 520.0', text)
    assert wide != text
    drafts('test-wide', PANEL, wide)
    now, draft = screens.shoot('hud'), screens.shoot('hud', 'draft:test-wide')
    assert not now['errors'] and not draft['errors']
    a, b = (screens.find_panel(s, 'TankPanel') for s in (now, draft))
    assert b['w'] > a['w'] * 1.3
    left, top, *_ = screens.changed(now, draft)
    assert left < .2 and top > .7               # only the corner of the panel
    text, picture = screens.marked('hud', 'draft:test-wide', [[.05, .9]], [])
    assert 'TankPanel' in text and picture.size == (1920, 1080)


@needs_game
def test_the_page_gets_what_it_asks_for(monkeypatch, tmp_path):
    """Through the module's own process, as the page does it."""
    monkeypatch.setenv('STUDIO_STAND_IN', '1')  # its pictures stay apart
    monkeypatch.setattr(places, 'LOCAL', places.ROOT / '.studio/stand-in')
    # The module looks in HOME. In a job that is the owner's folder, where the
    # sandbox lets nobody write.
    monkeypatch.setattr(places, 'HOME', places.ROOT)
    monkeypatch.setenv('UV_OFFLINE', '1')       # see test_workbench.py
    folder = Path(__file__).parents[1] / 'module'
    module = modules.Module(folder)

    def ask(name, /, **q):
        status, kind, body = module.ask('GET', name, q)
        assert status == 200, body
        return json.loads(body) if 'json' in kind else body
    try:
        assert {'hud', 'settings'} <= {
            s['key'] for s in ask('screen_list')['screens']}
        assert ask('screen_stamp')['stamp']
        shot = ask('screen', key='settings')
        assert ask('picture', name=shot['picture'])[:4] == b'\x89PNG'
        assert ask('difference', key='settings') is None
        # A picture that differs: the answer is a box, not an error.
        kept = places.LOCAL / 'screens' / shot['picture']
        original = kept.read_bytes()
        screens.shoot('settings', 'HEAD')
        try:
            Image.open(kept).point(lambda v: 255 - v).save(kept)
            box = ask('difference', key='settings', before='HEAD')
        finally:
            kept.write_bytes(original)
        assert len(box) == 4
    finally:
        module.stop()


@needs_game
def test_a_broken_draft_says_what_is_wrong(local, drafts):
    drafts('test-broken', 'ui/main_menu.gd', 'extends Control\nfunc x(:\n')
    shot = screens.shoot('settings', 'draft:test-broken')
    assert any('main_menu.gd' in e for e in shot['errors'])
