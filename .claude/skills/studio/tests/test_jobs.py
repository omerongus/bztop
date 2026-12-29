"""Jobs: a copy for each, accepted as one commit or dropped. No tokens."""
import os
import subprocess
import sys

import pytest
from test_studio import (call, card, game, lines, open_question,  # noqa: F401
                         say, site, state, until)

import agents
import jobs
import places
import stand_in
import talk


def git(*args, folder=None):
    return subprocess.run(['git', '-C', folder or places.ROOT, *args],
                          check=True, capture_output=True, text=True).stdout


@pytest.fixture(autouse=True)
def project(game, monkeypatch, tmp_path):      # noqa: F811
    """The project of test_studio as a repository, with a designer."""
    monkeypatch.setattr(jobs, 'COPIES', tmp_path / 'copies')
    monkeypatch.setenv('XDG_CACHE_HOME', str(tmp_path / 'cache'))
    for who in ('AUTHOR', 'COMMITTER'):
        monkeypatch.setenv(f'GIT_{who}_NAME', 'Owner')
        monkeypatch.setenv(f'GIT_{who}_EMAIL', 'owner@example.com')
    (places.AGENTS / 'maker.md').write_text(
        '---\nname: maker\nmodel: haiku\ncopy: yes\nskills: maps\n---\nDraw.')
    (game / '.gitignore').write_text('.studio\nbuild\n')
    (game / 'TODO.md').write_text('one\n')
    (game / 'a.txt').write_text('first\n')
    git('init', '-q', '-b', 'main')
    git('add', '-A')
    git('commit', '-qm', 'start')
    return game


def start(site, text='make b.txt'):             # noqa: F811
    status, out = call(site, '/send', {'agent': 'maker', 'text': text})
    assert status == 200, out
    return out['agent']


def quiet(site, name):                          # noqa: F811
    until(lambda: state(site, name) == 'idle')
    return site.office.jobs.find(name)


def accept(site, name, title='A title'):        # noqa: F811
    return call(site, '/accept', {'agent': name, 'title': title})


def test_a_message_starts_a_job_in_its_own_copy(site, project):  # noqa: F811
    name = start(site)
    job = quiet(site, name)
    assert name == 'maker-1' and job['title'] == 'make b.txt'
    assert not (project / 'b.txt').exists()
    changes = call(site, f'/changes?agent={name}')[1]
    assert [f['name'] for f in changes['files']] == ['b.txt']
    assert changes['into'] == 'main' and '+maker-1' in changes['diff']
    assert git('status', '--porcelain') == ''
    assert start(site, 'hello') == 'maker-2'


def test_accepting_makes_one_commit(site, project):  # noqa: F811
    name = start(site)
    quiet(site, name)
    say(site, 'make c.txt', name)
    until(lambda: len(lines(site, 'agent', name)) == 2)
    job = quiet(site, name)
    status, out = accept(site, name, 'Two files')
    assert status == 200, out
    assert git('log', '--format=%s').split('\n')[:2] == ['Two files', 'start']
    assert (project / 'c.txt').exists() and git('status', '--porcelain') == ''
    assert job['state'] == 'accepted' and job['commit'] == out['commit']
    assert not (jobs.COPIES / places.mark(project) / name).exists()
    assert git('branch', '--format=%(refname:short)') == 'main\n'
    assert len(git('log', '--format=%s', f'refs/studio/{name}')
               .splitlines()) == 3              # the steps are kept
    assert call(site, f'/history?agent={name}')[1]
    # Another message to a finished job starts a new one.
    assert call(site, '/send', {'agent': name, 'text': 'more'})[1] == {
        'agent': 'maker-2'}


def test_what_the_owner_did_meanwhile_stays(site, project):  # noqa: F811
    name = start(site)
    quiet(site, name)
    (project / 'mine.txt').write_text('mine')
    git('add', 'mine.txt')
    (project / 'a.txt').write_text('changed, not committed\n')
    assert accept(site, name)[0] == 200
    assert git('status', '--porcelain') == ' M a.txt\nA  mine.txt\n'


def test_changes_of_the_owner_in_the_same_file_stop_it(
        site, project):                         # noqa: F811
    name = start(site, 'make a.txt')
    quiet(site, name)
    (project / 'a.txt').write_text('mine\n')
    status, out = accept(site, name)
    assert status == 400 and 'a.txt' in out['error']
    assert (project / 'a.txt').read_text() == 'mine\n'
    git('checkout', 'a.txt')
    assert accept(site, name)[0] == 200


def test_notes_in_both_places_do_not_stop_it(site, project):  # noqa: F811
    (project / 'TODO.md').write_text(''.join(f'{i}\n' for i in range(20)))
    git('commit', '-qam', 'todo')
    name = start(site, 'hello')
    job = quiet(site, name)
    text = (project / 'TODO.md').read_text()
    (places.Path(job['folder']) / 'TODO.md').write_text(text + 'job\n')
    (project / 'TODO.md').write_text('mine\n' + text)
    assert accept(site, name)[0] == 200
    assert (project / 'TODO.md').read_text() == 'mine\n' + text + 'job\n'


def test_a_conflict_goes_back_to_the_agent(site, project):  # noqa: F811
    one, two = start(site, 'make a.txt'), start(site, 'make a.txt')
    quiet(site, one), quiet(site, two)
    assert accept(site, one)[0] == 200
    status, out = accept(site, two)
    assert (status, out) == (200, {'conflict': ['a.txt']})
    until(lambda: len(lines(site, 'agent', two)) == 2)
    job = quiet(site, two)
    file = places.Path(job['folder']) / 'a.txt'
    assert '<<<<<<<' in file.read_text()
    say(site, 'finish', two)                    # refused: not solved yet
    until(lambda: state(site, two) == 'idle')
    assert job['state'] == 'open'
    assert accept(site, two)[1] == {'conflict': ['a.txt']}
    quiet(site, two)
    file.write_text('both\n')
    assert accept(site, two)[0] == 200
    assert (project / 'a.txt').read_text() == 'both\n'
    assert git('log', '--format=%P', '-1').count(' ') == 0   # no merge commit


def test_dropping_leaves_the_project_as_it_was(site, project):  # noqa: F811
    name = start(site)
    quiet(site, name)
    assert call(site, '/drop', {'agent': name})[0] == 200
    assert git('status', '--porcelain') == '' and not (
        project / 'b.txt').exists()
    assert 'b.txt' in git('ls-tree', '--name-only', f'refs/studio/{name}')
    assert site.office.jobs.find(name)['state'] == 'dropped'
    assert call(site, '/drop', {'agent': name})[0] == 400


def test_a_dropped_job_takes_its_question_along(site):  # noqa: F811
    name = start(site, 'ask')
    assert open_question(site)['agent'] == name
    call(site, '/drop', {'agent': name})
    assert all(q['answered'] for q in talk.load()['questions'])


def test_finish_makes_it_ready_and_a_message_opens_it(site):  # noqa: F811
    name = start(site, 'finish')
    job = quiet(site, name)
    assert job['state'] == 'ready' and job['title'] == 'A finished job'
    assert lines(site, 'finish', name)[0]['text'] == 'It works.'
    say(site, 'hello', name)
    until(lambda: job['state'] == 'open')


def test_more_jobs_than_places_wait_in_a_queue(site):  # noqa: F811
    names = [start(site, 'slow') for _ in range(jobs_at_once())]
    until(lambda: all(state(site, n) == 'working' for n in names))
    last = start(site)
    until(lambda: state(site, last) == 'queued')
    assert accept(site, last)[0] == 400
    call(site, '/stop', {'agent': names[0]})
    until(lambda: lines(site, 'agent', last))
    # One that waits for the owner needs no place.
    asks = start(site, 'run git push')
    card(site, asks)


def jobs_at_once():
    return agents.JOBS_AT_ONCE


def test_jobs_go_on_after_a_restart(site):      # noqa: F811
    name = start(site)
    quiet(site, name)
    busy = [start(site, 'slow') for _ in range(jobs_at_once())]
    until(lambda: all(state(site, n) == 'working' for n in busy))
    waiting = start(site, 'make z.txt')
    until(lambda: state(site, waiting) == 'queued')
    again = agents.Office(stand_in.StandIn)     # reads the same files
    assert again.talks[name].session == site.office.talks[name].session
    until(lambda: (again.talks[waiting].root / 'z.txt').exists())


def test_the_module_of_a_job_shows_its_copy(site, project):  # noqa: F811
    path = places.SKILLS / 'maps/module/module.py'
    name = start(site, 'hello')
    folder = places.Path(quiet(site, name)['folder'])
    mine = folder / path.relative_to(project)
    mine.write_text(mine.read_text().replace('+= 1', '+= 7'))
    assert call(site, f'/m/maps@{name}/more', {}) == (200, {'n': 7})
    assert call(site, '/m/maps/more', {}) == (200, {'n': 1})
    call(site, '/drop', {'agent': name})
    assert call(site, f'/m/maps@{name}/more', {}) == (200, {'n': 2})


def test_leftovers_of_the_sandbox_are_not_saved(site):  # noqa: F811
    name = start(site, 'hello')
    folder = places.Path(quiet(site, name)['folder'])
    (folder / '.bashrc').write_text('')
    (folder / '.real').write_text('x')
    say(site, 'make b.txt', name)
    until(lambda: len(lines(site, 'agent', name)) == 2)
    quiet(site, name)
    found = git('ls-files', folder=folder).split()
    assert '.real' in found and '.bashrc' not in found


def test_before_is_where_the_job_began(site, project):  # noqa: F811
    first = git('rev-parse', 'HEAD').strip()
    name = start(site)
    folder = quiet(site, name)['folder']
    (project / 'c.txt').write_text('new')       # the owner goes on
    git('add', '-A')
    git('commit', '-qm', 'later')
    code = ('import places, game; places.ROOT = game.ROOT = '
            f'places.Path({folder!r}); print(game.commit())')
    seen = subprocess.run(
        [sys.executable, '-c', code], cwd=places.HERE, check=True,
        env={**os.environ, 'STUDIO_HOME': str(project)},
        capture_output=True, text=True).stdout.strip()
    assert seen == first != git('rev-parse', 'HEAD', folder=folder).strip()


def test_it_says_what_the_copy_lacks(site, project):  # noqa: F811
    (project / 'a.txt').write_text('changed')
    (project / 'TODO.md').write_text('changed')     # notes need no warning
    name = start(site)
    quiet(site, name)
    said = lines(site, 'info', name)[0]['text']
    assert 'a.txt' in said and 'TODO.md' not in said
