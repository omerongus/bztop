"""Checks of a finished job, and plans. No tokens."""
import subprocess

import pytest
from test_jobs import accept, git, project, quiet, start  # noqa: F401
from test_studio import (call, game, lines, say, site, state,  # noqa: F401
                         until)

import agents
import checks
import places
import stand_in


@pytest.fixture
def team(project):                              # noqa: F811
    (places.AGENTS / 'reviewer.md').write_text(
        '---\nname: reviewer\nskills: review\n---\nRead.')
    (places.AGENTS / 'scout.md').write_text(
        '---\nname: scout\nhelper: yes\n---\nSearch.')
    return project


def finished(site, name):                       # noqa: F811
    until(lambda: lines(site, 'ready', name))
    return quiet(site, name)


def titles(job):
    return [(c['title'], c['good']) for c in job['checks']]


def tests_that(monkeypatch, *results):
    """Stands in for the tests of the game."""
    left = list(results)

    async def run(folder, command, limit=0):
        return left.pop(0), 'what the tests said'
    monkeypatch.setattr(checks, 'run', run)
    monkeypatch.setattr(checks, 'commands', lambda folder, files:
                        [('Tests of the game', ['tests'])])


# --- Checks -----------------------------------------------------------------

def test_a_finished_job_is_reviewed(team, site):  # noqa: F811
    name = start(site, 'make x.gd')
    quiet(site, name)
    say(site, 'finish', name)
    job = finished(site, name)
    assert job['state'] == 'ready' and not job['problems']
    assert titles(job) == [('Review', True)], job['checks']
    # The review is a conversation of its own; its tokens are counted.
    assert name + '-review' not in site.office.talks
    assert site.office.view()['today']['reviewer'] == 300
    assert accept(site, name)[0] == 200


def test_problems_go_back_twice_and_then_to_the_owner(team, site):  # noqa: F811
    name = start(site, 'make bad.gd')
    quiet(site, name)
    say(site, 'finish', name)
    # The stand-in only repeats what it is told, so it is done after one.
    until(lambda: site.office.jobs.find(name).get('rounds') == 1)
    job = quiet(site, name)
    assert job['state'] == 'open'
    assert 'This is bad.' in lines(site, 'agent', name)[-1]['text']
    for rounds in range(2, checks.ROUNDS + 1):
        site.office.do(site.office.talks[name].finish('Again', 'Tried.'))
        until(lambda n=rounds: job['state'] == 'checking')
        site.office.call(turn, site, name)
        until(lambda n=rounds: job.get('rounds') == n)
        quiet(site, name)
    site.office.do(site.office.talks[name].finish('Again', 'Tried.'))
    until(lambda: job['state'] == 'checking')
    site.office.call(turn, site, name)
    job = finished(site, name)
    assert job['state'] == 'ready' and 'This is bad.' in job['problems']


def turn(site, name):                           # noqa: F811
    """The agent ends its turn."""
    site.office.loop.create_task(site.office.talks[name].turned(
        stand_in.ResultMessage('s')))


def test_failed_tests_go_back_without_a_review(team, site, monkeypatch):  # noqa: F811
    tests_that(monkeypatch, False)
    name = start(site, 'make x.gd')
    quiet(site, name)
    say(site, 'finish', name)
    until(lambda: site.office.jobs.find(name).get('rounds') == 1)
    job = quiet(site, name)
    assert titles(job) == [('Tests of the game', False)]
    assert 'what the tests said' in lines(site, 'agent', name)[-1]['text']


def test_notes_alone_are_not_reviewed(team, site):  # noqa: F811
    name = start(site, 'make kb/x.md')
    quiet(site, name)
    say(site, 'finish', name)
    assert finished(site, name)['checks'] == []


@pytest.fixture
def endless(monkeypatch):
    """Tests that never end."""
    import asyncio

    async def run(folder, command, limit=0):
        await asyncio.sleep(3600)
    monkeypatch.setattr(checks, 'run', run)
    monkeypatch.setattr(checks, 'commands',
                        lambda folder, files: [('Tests', ['tests'])])


def checking(site):                             # noqa: F811
    name = start(site, 'finish')
    until(lambda: state(site, name) == 'checking')
    return name


def test_the_owner_can_stop_the_checks(team, site, endless):  # noqa: F811
    name = checking(site)
    assert accept(site, name)[0] == 400
    call(site, '/stop', {'agent': name})
    job = finished(site, name)
    assert job['state'] == 'ready' and 'stopped' in job['problems']


def test_a_message_during_the_checks_opens_the_job(team, site, endless):  # noqa: F811
    name = checking(site)
    say(site, 'hello', name)
    until(lambda: len(lines(site, 'agent', name)) == 2)
    assert quiet(site, name)['state'] == 'open'


def test_checks_go_on_after_a_restart(team, site, endless):  # noqa: F811
    name = checking(site)
    site.office.close()
    again = agents.Office(stand_in.StandIn)
    until(lambda: again.talks[name].state == 'checking')
    again.close()


def test_what_is_tested_follows_from_what_changed(tmp_path):
    (tmp_path / 'tools').mkdir()
    (tmp_path / 'tools/run_tests.sh').touch()
    (tmp_path / '.claude/skills/balance/tests').mkdir(parents=True)

    def of(*files):
        return [t for t, _ in checks.commands(tmp_path, files)]
    assert of('units/unit.gd', 'kb/log.md') == ['Tests of the game']
    assert of('.claude/skills/balance/scripts/arena.gd') == [
        'Tests of the skill balance']
    assert of('kb/log.md', 'README.md', '.claude/skills/x/SKILL.md') == []


def test_tests_run_behind_a_wall(project, tmp_path):  # noqa: F811
    import asyncio
    folder = tmp_path / 'copy'
    git('worktree', 'add', '-q', folder)
    script = ('echo x > inside; '
              f'for f in {project}/out ~/out {project}/.git/out; do '
              '(echo x > $f) 2>/dev/null && [ -e $f ] && echo "wrote $f"; '
              'done; git status --short; '
              'timeout 5 bash -c "echo > /dev/tcp/1.1.1.1/53" 2>/dev/null '
              '&& echo online; exit 3')
    good, out = asyncio.run(checks.run(folder, ['bash', '-c', script]))
    assert not good and out.splitlines()[-1] == '?? inside'
    assert 'online' not in out and 'game/out' not in out
    assert 'game/.git/out' not in out
    assert not (places.Path.home() / 'out').exists()


def test_a_test_run_that_hangs_is_ended(project):  # noqa: F811
    import asyncio
    good, out = asyncio.run(checks.run(project, ['sleep', '97531'], .3))
    assert not good and 'did not end' in out
    assert not subprocess.run(['pgrep', '-f', 'sleep 97531'],
                              capture_output=True).stdout


# --- Plans ------------------------------------------------------------------

def proposed(site):                             # noqa: F811
    say(site, 'plan')
    return until(lambda: [p for p in site.office.view()['plans']
                          if p['state'] == 'proposed'])[0]


def do(site, plan, what, **more):               # noqa: F811
    return call(site, '/plan', {'id': plan['id'], 'do': what, **more})


def test_a_plan_starts_its_jobs_in_order(site):  # noqa: F811
    plan = proposed(site)
    assert not site.office.jobs.all             # nothing before the owner
    items = [dict(plan['items'][0], title='Other name'), plan['items'][1]]
    assert do(site, plan, 'start', items=items)[0] == 200
    first = quiet(site, 'maker-1')
    assert first['title'] == 'Other name' and len(site.office.jobs.all) == 1
    assert accept(site, 'maker-1')[0] == 200
    until(lambda: lines(site, 'agent', 'maker-2'))
    told = lines(site, 'you', 'maker-2')[0]['text']
    assert 'make 2.txt' in told and 'Other name' not in told.split('\n')[0]
    quiet(site, 'maker-2')
    call(site, '/drop', {'agent': 'maker-2'})
    # Who proposed it hears how it went.
    assert 'plan is over' in until(lambda: [
        x for x in lines(site, 'you') if 'over' in x['text']])[0]['text']
    assert site.office.view()['plans'] == []


def test_jobs_left_out_do_not_block_the_others(site):  # noqa: F811
    plan = proposed(site)
    items = [dict(plan['items'][0], keep=False), plan['items'][1]]
    do(site, plan, 'start', items=items)
    assert quiet(site, 'maker-1')['title'] == 'Second file'


def test_a_dropped_job_holds_what_comes_after_it(site):  # noqa: F811
    plan = proposed(site)
    do(site, plan, 'start', items=plan['items'])
    quiet(site, 'maker-1')
    call(site, '/drop', {'agent': 'maker-1'})
    assert len(site.office.jobs.all) == 1
    assert do(site, plan, 'go', n=2)[0] == 200
    assert quiet(site, 'maker-2')['title'] == 'Second file'
    assert do(site, plan, 'go', n=2)[0] == 400  # only once


def test_a_plan_can_be_refused_or_replaced(site):  # noqa: F811
    old = proposed(site)
    until(lambda: state(site) == 'idle')
    say(site, 'plan')
    new = until(lambda: [p for p in site.office.view()['plans']
                         if p['id'] != old['id']])[0]
    assert do(site, old, 'start', items=old['items'])[0] == 400
    assert do(site, new, 'refuse')[0] == 200
    assert site.office.view()['plans'] == [] and not site.office.jobs.all


@pytest.mark.parametrize('job, why', [
    ({'title': 'A', 'goal': 'b', 'agent': 'one'}, 'does not work in jobs'),
    ({'title': 'A', 'goal': 'b', 'agent': 'maker', 'after': [1]}, 'before it'),
    ({'title': 'A', 'agent': 'maker'}, 'a title and a goal')])
def test_mistakes_in_a_plan_go_back_to_the_agent(site, job, why):  # noqa: F811
    with pytest.raises(ValueError, match=why):
        site.office.plans.add('one', 'x', [job], site.office.people)


def test_a_plan_goes_on_after_a_restart(site):  # noqa: F811
    import plans
    plan = proposed(site)
    # It is seen a moment before it is in the file.
    until(lambda: any(p == plan for p in plans.Plans().all))


def test_helpers_are_not_on_the_page(team, site):  # noqa: F811
    assert 'scout' not in site.office.people
    assert 'reviewer' in site.office.people
