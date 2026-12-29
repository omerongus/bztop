"""The base on Home: who is where. The facts are in page/cast.js, which draws
nothing, so node can run it."""
import json
import re
import shutil
import subprocess
from pathlib import Path

import pytest

SKILLS = Path(__file__).parents[2]
PAGE = SKILLS / 'studio/scripts/page'
pytestmark = pytest.mark.skipif(not shutil.which('node'), reason='no node')

TEAM = [('story', 'boss'), ('plot', 'story'), ('voices', 'story'),
        ('goals', 'boss'), ('ground', 'goals')]
AGENTS = [{'name': n, 'title': n.title(), 'team': []}
          for n in ('design', 'engineer', 'producer', 'reviewer', 'sound')] + [
    {'name': 'boss', 'title': 'Boss', 'team': [
        {'name': n, 'title': n.title(), 'reports_to': lead}
        for n, lead in TEAM]}]


def run(code, **given):
    """What the expression `code` gives, with everything of cast.js."""
    script = (f'import * as m from {json.dumps((PAGE / "cast.js").as_uri())};'
              f'const {{ {", ".join(["agents", *given])} }} = '
              f'{json.dumps({"agents": AGENTS, **given})};'
              f'console.log(JSON.stringify({code}))')
    done = subprocess.run(['node', '--input-type=module', '-e', script],
                          capture_output=True, text=True, timeout=20)
    assert done.returncode == 0, done.stderr
    return json.loads(done.stdout)


def talk(name, state, doing=None, **more):
    return {'name': name, 'agent': name.split('-')[0], 'state': state,
            'doing': doing, 'team': [], 'approvals': [], **more}


def cast(talks=(), jobs=(), **more):
    state = {'agents': AGENTS, 'talks': talks, 'limit': None, 'plans': [],
             'jobs': [{'id': i, 'state': s} for i, s in jobs],
             'talk': {'questions': []}, **more}
    return {p['id']: p for p in run('m.cast(state)', state=state)}


def test_everybody_is_there_and_off_duty():
    folk = cast()
    assert len(folk) == len(AGENTS) + len(TEAM)
    assert {p['mood'] for p in folk.values()} == {'off'}


@pytest.mark.parametrize('talk, job, mood', [
    (talk('design-1', 'working'), 'open', 'works'),
    (talk('design-1', 'queued'), 'open', 'queued'),
    (talk('design-1', 'checking'), 'checking', 'checked'),
    (talk('design-1', 'idle'), 'ready', 'ready'),
    (talk('design-1', 'idle'), 'open', 'turn'),
    (talk('design-1', 'idle'), 'accepted', 'off'),
    (talk('design-1', 'waiting', approvals=[1]), 'open', 'waits')])
def test_what_somebody_does(talk, job, mood):
    me = cast([talk], [('design-1', job)])['design']
    assert me['mood'] == mood
    assert me['talk'] == 'design-1'             # a click opens the job


def test_the_most_important_job_is_shown():
    folk = cast([talk('design-1', 'idle'), talk('design-2', 'working')],
                [('design-1', 'open'), ('design-2', 'open')])
    assert folk['design']['talk'] == 'design-2'


def test_a_plan_or_a_question_brings_somebody_to_the_front():
    idle = [talk('producer', 'idle'), talk('sound', 'idle')]
    folk = cast(idle, plans=[{'by': 'producer', 'state': 'proposed'}], talk={
        'questions': [{'agent': 'sound', 'answered': 0}]})
    assert folk['producer']['mood'] == folk['sound']['mood'] == 'waits'


def test_the_reviewer_works_while_a_job_is_checked():
    doing = {'tool': 'Read', 'text': 'a.gd', 'who': ''}
    folk = cast([talk('design-1', 'checking', doing)],
                [('design-1', 'checking')])
    assert folk['reviewer']['mood'] == 'works'
    assert folk['reviewer']['doing'] == doing
    assert folk['reviewer']['talk'] == 'design-1'


def test_the_team_works_at_its_tables():
    does = {'tool': 'Write', 'text': 'a.md', 'who': 'plot'}
    folk = cast([talk('boss-1', 'working', does, team=[
        {'name': 'plot', 'doing': does}])], [('boss-1', 'open')])
    assert folk['plot']['mood'] == 'works' and folk['plot']['doing'] == does
    assert folk['voices']['mood'] == 'off'
    assert folk['boss']['doing'] is None and folk['boss']['helper'] == ''
    assert folk['plot']['table'] == folk['story']['table'] == 'story'
    assert folk['ground']['table'] == 'goals' and folk['boss']['table'] == ''


def test_a_helper_from_outside_is_seen():
    folk = cast([talk('design-1', 'working', {'tool': 'Read', 'text': 'a',
                                              'who': 'scout'})],
                [('design-1', 'open')])
    assert folk['design']['helper'] == 'scout'


def test_with_the_usage_limit_reached_workers_sleep():
    talks = [talk('design-1', 'working'), talk('sound', 'waiting')]
    folk = cast(talks, [('design-1', 'open')], limit={'status': 'rejected'})
    assert folk['design']['mood'] == 'asleep'
    assert folk['sound']['mood'] == 'waits'
    folk = cast(talks, [('design-1', 'open')],
                limit={'status': 'allowed_warning'})
    assert folk['design']['mood'] == 'works'


@pytest.mark.parametrize('width', [0, 346, 700])
def test_everybody_has_a_place_of_their_own(width):
    plan = run(f'm.plan(agents, {width})')
    assert plan['width'] >= width
    names = {a['name'] for a in AGENTS} | {n for n, _ in TEAM}
    assert set(plan['seats']) == names
    places = [(s['x'], s['y']) for s in plan['seats'].values()]
    assert len(set(places)) == len(places)
    assert all(5 <= x <= plan['width'] - 5 and y < plan['height']
               for x, y in places)


def test_a_larger_or_smaller_company_fits_too():
    for some in (AGENTS[:1], AGENTS[5:], AGENTS * 1, AGENTS + [
            {**a, 'name': a['name'] + '2', 'team': [
                {**m, 'name': m['name'] + '2', 'reports_to':
                 m['reports_to'] + '2'} for m in a['team']]}
            for a in AGENTS]):
        plan = run('m.plan(some, 0)', some=some)
        assert len(plan['seats']) == sum(1 + len(a['team']) for a in some)


def test_nobody_walks_over_a_desk():
    """From every seat to every other, to its side and to the front."""
    hits = run('''(() => {
      const p = m.plan(agents, 0), out = [], seats = Object.entries(p.seats);
      const inside = (x, y) => p.desks.some(d =>
        Math.abs(x - d.x) < 12 && y > d.y - 12 && y < d.y);
      const goals = [...seats.map(([n, s]) => [n, m.beside(s)]),
        ['front', m.queue(p, 0, 3)]];
      for (const [a, from] of seats) for (const [b, to] of goals) {
        if (a === b) continue;
        let [x, y] = [from.gap, from.y];
        for (const [u, v] of m.route(from, to).slice(1)) {
          for (let i = 0; i <= 40; i++)
            if (inside(x + (u - x) * i / 40, y + (v - y) * i / 40)) {
              out.push([a, b]);
              break;
            }
          if (x !== u && y !== v) out.push([a, b, 'slanted']);
          [x, y] = [u, v];
        }
        if (x !== to.x || y !== to.y) out.push([a, b, 'elsewhere']);
      }
      return out;
    })()''')
    assert hits == []


@pytest.mark.parametrize('n', [1, 3, 40])
def test_many_can_wait_in_front(n):
    places = run(f'Array.from({{length: {n}}}, (_, i) => '
                 f'm.queue(m.plan(agents, 0), i, {n}).x)')
    assert len(set(places)) == n
    assert 5 <= min(places) and max(places) <= run('m.plan(agents, 0).width')


def test_the_colours_are_those_of_the_game():
    game = (SKILLS / 'graphics/scripts/sfgfx/palette.py').read_text()
    ramps = re.findall(r"ramp\('((?:[0-9a-f]{6} ?){5,})'\)",
                       (PAGE / 'pixels.js').read_text())
    assert len(ramps) > 10
    assert [r for r in ramps if r not in game] == []
