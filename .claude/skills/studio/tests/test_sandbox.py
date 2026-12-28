"""What the sandbox is told. That it holds was tried with real agents:
kb/decisions/2026-12-28-studio-team.md."""
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
import places  # noqa: E402
import rules  # noqa: E402
import sandbox  # noqa: E402


@pytest.fixture
def files(monkeypatch, tmp_path):
    root = tmp_path / 'game'
    monkeypatch.setattr(places, 'ROOT', root)
    monkeypatch.setattr(places, 'LOCAL', root / '.studio')
    monkeypatch.setattr(places, 'TALK', root / 'docs/studio/talk.json')
    monkeypatch.setenv('XDG_CACHE_HOME', str(tmp_path / 'cache'))
    places.LOCAL.mkdir(parents=True)
    (places.LOCAL / 'design.jsonl').write_text('')
    subprocess.run(['git', 'init', '-q', root], check=True)
    for name in ('units', 'kb', 'docs/design'):
        (root / name).mkdir(parents=True)
    return sandbox.settings(root)['filesystem']


def test_it_never_runs_without_the_sandbox(files):
    s = sandbox.settings(places.ROOT)
    assert s['enabled'] and s['failIfUnavailable']
    assert s['network']['strictAllowlist']


def test_what_decides_about_agents_cannot_be_written(files):
    for name in rules.PROTECTED:
        if name != '.studio':                   # the tools write there
            assert str(places.ROOT / name) in files['denyWrite']
    assert str(places.LOCAL / 'design.jsonl') in files['denyWrite']
    assert str(places.ROOT / '.git') in files['denyWrite']


def test_an_agent_without_a_copy_writes_only_its_notes(files):
    denied = sandbox.settings(places.ROOT, ('kb',))['filesystem']['denyWrite']
    root = places.ROOT
    assert {str(root / 'units'), str(root / 'docs/design')} <= set(denied)
    assert not {str(root / 'kb'), str(root / 'docs/studio')} & set(denied)
    assert str(root / 'units') not in files['denyWrite']


def test_a_copy_shares_the_plays_but_not_the_conversations(files, tmp_path):
    files = sandbox.settings(tmp_path / 'copy')['filesystem']
    assert str(places.LOCAL / 'plays') in files['allowWrite']
    assert str(places.TALK.parent) in files['allowWrite']
    assert str(places.LOCAL) not in files['allowWrite']


def test_home_is_closed_but_for_the_tools(files):
    assert str(Path.home()) in files['denyRead']
    assert str(places.ROOT) in files['allowRead']
    assert not any('.ssh' in p or '.claude' in p for p in files['allowRead'])


def test_a_worktree_protects_the_repository_it_belongs_to(files, tmp_path,
                                                          monkeypatch):
    def git(*args):
        subprocess.run(['git', '-C', places.ROOT, '-c', 'user.name=a', '-c',
                        'user.email=a@example.com', *args], check=True,
                       capture_output=True)
    git('commit', '--allow-empty', '-m', 'x')
    git('worktree', 'add', str(tmp_path / 'copy'))
    repository = str(places.ROOT / '.git')
    monkeypatch.setattr(places, 'ROOT', tmp_path / 'copy')
    assert sandbox.git_folder() == repository


@pytest.mark.skipif(not shutil.which('Xvfb'), reason='needs Xvfb')
def test_the_screen_starts_once_and_ends():
    screen = sandbox.Screen()
    name = screen.start()
    assert name.startswith(':') and screen.start() == name
    screen.stop()
    assert screen.process.poll() is not None


def test_without_xvfb_there_is_no_screen(monkeypatch):
    monkeypatch.setenv('PATH', '')
    assert sandbox.Screen().start() == ''
