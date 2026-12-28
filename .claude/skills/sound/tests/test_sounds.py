"""Measuring sounds made here, and the real library."""
import shutil
import sys
from pathlib import Path

import numpy as np
import pytest

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
import sounds  # noqa: E402

RATE = 22050
needs_godot = pytest.mark.skipif(not shutil.which(sounds.game.GODOT),
                                 reason='needs Godot')


def tone(hz, level=.5, seconds=.5, loop=False, volume=0):
    t = np.arange(int(seconds * RATE)) / RATE
    return {'rate': RATE, 'samples': level * np.sin(2 * np.pi * hz * t),
            'numbers': {'volume_db': volume, 'loop': loop}}


def test_a_weighting_is_that_of_the_standard():
    """IEC 61672-1, table 3: 0 dB at 1 kHz, -19.1 at 100 Hz, +1.0 at 4 kHz."""
    for hz, db in ((1000, 0), (100, -19.1), (4000, 1.0), (31.5, -39.4)):
        assert 20 * np.log10(sounds.heard(hz)) == pytest.approx(db, abs=.15)


def test_loudness_of_a_plain_tone():
    """A sine of level .5 has an RMS of .5 / sqrt(2): -9.0 dB."""
    m = sounds.measure(tone(1000))
    assert m['loud'] == pytest.approx(-9.03, abs=.1)
    assert m['bright'] == pytest.approx(1000, rel=.01)
    assert sounds.measure(tone(1000, volume=-6))['loud'] == pytest.approx(
        -15.03, abs=.1)
    assert sounds.measure(tone(100))['loud'] < m['loud'] - 18


def test_short_sounds_seem_quieter():
    long, short = (sounds.measure(tone(1000, seconds=s))['loud']
                   for s in (.5, .01))
    assert short < long - 5


def test_what_is_odd_is_said():
    all_ = {n: sounds.measure(s) for n, s in {
        'a': tone(1000), 'b': tone(900), 'c': tone(1100),
        'faint': tone(1000, .02), 'harsh': {
            **tone(1000), 'samples': np.sign(tone(1000)['samples'])},
        'loop': {**tone(1000, loop=True), 'samples': np.linspace(
            -.5, .5, RATE)}}.items()}
    odd = sounds.warnings(all_)
    assert 'nearly silent' in odd['faint']
    assert any('harsh' in x for x in odd['harsh'])
    assert any('clicks' in x for x in odd['loop'])
    assert not {'a', 'b', 'c'} & set(odd)


@needs_godot
def test_a_change_is_heard_but_not_written(tmp_path):
    before = (sounds.game.ROOT / sounds.LIBRARY).read_text()
    now = sounds.render(['cannon'], out=tmp_path)['cannon']
    tried = sounds.render(['cannon'], {'cannon.duration': 1})['cannon']
    assert (tmp_path / 'cannon.wav').exists()
    assert len(tried['samples']) == RATE > len(now['samples'])
    assert (sounds.game.ROOT / sounds.LIBRARY).read_text() == before


@needs_godot
def test_mistakes_are_explained():
    with pytest.raises(ValueError, match='no number "cannon.colour"'):
        sounds.render(['cannon'], {'cannon.colour': 1})
    with pytest.raises(ValueError, match='no sound "moo"'):
        sounds.render(['moo'])


@needs_godot
def test_apply_changes_only_that_number(tmp_path):
    path = tmp_path / sounds.LIBRARY
    path.parent.mkdir()
    old = (sounds.game.ROOT / sounds.LIBRARY).read_text()
    path.write_text(old)
    sounds.apply({'cannon.decay': 3, 'cannon.attack': .01}, tmp_path)
    before, after = old.splitlines(), path.read_text().splitlines()
    block = after[after.index('[sub_resource type="Resource" id="cannon"]'):
                  after.index('[sub_resource type="Resource" id='
                              '"heavy_cannon"]')]
    assert 'decay = 3' in block and 'attack = 0.01' in block
    assert sorted(set(after) - set(before)) == ['attack = 0.01', 'decay = 3']


def test_every_sound_of_the_library_is_played():
    assert [n for n, where in sounds.used().items() if not where] == []
