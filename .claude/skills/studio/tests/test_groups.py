"""Teams: who may start and talk to whom, and what the page sees. No tokens."""
import asyncio
from types import SimpleNamespace

import pytest
from test_jobs import project, quiet  # noqa: F401
from test_studio import game, lines, say, site, until  # noqa: F401

import agents
import places
import team

PEOPLE = {'story': 'boss', 'plot': 'story', 'voices': 'story',
          'mechanics': 'boss', 'goals': 'mechanics', 'other': 'maker'}


def write(name, *more):
    folder = places.AGENTS / 'boss'
    folder.mkdir(exist_ok=True)
    (folder / f'{name}.md').write_text(
        '\n'.join(['---', f'name: {name}', 'model: haiku', *more, '---',
                   'Work.']))


@pytest.fixture
def crew(project):                              # noqa: F811
    (places.AGENTS / 'boss.md').write_text(
        '---\nname: boss\nmodel: haiku\nskills: maps\n---\nLead.')
    for name, lead in PEOPLE.items():
        write(name, f'reports_to: {lead}')
    return project


@pytest.fixture
def boss(crew, site):                           # noqa: F811
    return site.office.talks['boss']


def gate(boss, who, tool, **what):
    """(decision, new input or the reason) for an action of who."""
    data = {'tool_name': tool, 'tool_input': what}
    if who:
        data |= {'agent_id': f'id-{who}', 'agent_type': who}
    out = asyncio.run(boss.gate(data, '', None)).get('hookSpecificOutput')
    if out is None:                             # Claude Code judges
        return 'open', ''
    return out['permissionDecision'], out.get('updatedInput') \
        or out['permissionDecisionReason']


def start(boss, *names):
    return [boss.team.started(f'id-{n}', n) for n in names]


def tell(boss, me, to, text='Hello'):
    return asyncio.run(boss.team.say(me, to, text))


# --- Who --------------------------------------------------------------------

def test_who_talks_to_whom():
    members = {n: {'reports_to': lead} for n, lead in PEOPLE.items()}

    def circle(name):
        return set(team.circle(name, members))
    assert circle('plot') == {'story', 'voices'}
    assert circle('story') == {'boss', 'mechanics', 'plot', 'voices'}
    assert circle('boss') == {'story', 'mechanics'}
    assert circle('goals') == {'mechanics'}
    assert set(team.below('boss', members)) == set(PEOPLE) - {'other'}


def test_everybody_starts_only_the_own_group(boss):
    for who, whom, good in (
            ('', 'story', True), ('', 'plot', False), ('', 'other', False),
            ('story', 'plot', True), ('story', 'goals', False),
            ('story', 'mechanics', False), ('plot', 'voices', False),
            ('plot', 'scout', False), ('story', 'general-purpose', False),
            ('', 'scout', True)):
        verdict, _ = gate(boss, who, 'Agent', subagent_type=whom, prompt='x')
        assert (verdict == 'allow') == good, (who, whom)


def test_other_agents_cannot_use_the_team(crew, site):  # noqa: F811
    verdict, why = gate(site.office.talks['one'], '', 'Agent',
                        subagent_type='story', prompt='x')
    assert verdict == 'deny' and 'works for' in why


def test_helpers_never_run_behind_the_turn(boss):
    verdict, what = gate(boss, '', 'Agent', subagent_type='scout',
                         run_in_background=True)
    assert verdict == 'allow' and what['run_in_background'] is False


def test_only_the_agent_of_the_page_talks_with_the_owner(boss):
    for tool in ('AskUserQuestion', 'mcp__studio__ask_owner',
                 'mcp__studio__finish', 'mcp__studio__propose_work'):
        assert gate(boss, 'story', tool)[0] == 'deny'
    assert gate(boss, '', 'mcp__studio__ask_owner')[0] == 'allow'
    assert gate(boss, 'story', 'mcp__studio__team_say')[0] == 'allow'


def test_a_helper_goes_on_with_a_message_of_its_lead(boss):
    start(boss, 'story', 'plot')
    for who, to, good in (('', 'id-story', True), ('', 'story', True),
                          ('story', 'id-plot', True), ('', 'id-plot', False),
                          ('plot', 'id-story', False),
                          ('story', 'someone-else', False)):
        verdict, _ = gate(boss, who, 'SendMessage', to=to, message='Go on')
        assert (verdict == 'allow') == good, (who, to)
    boss.office.save()
    assert boss.office.saved['boss']['known'] == {'id-story': 'story',
                                                  'id-plot': 'plot'}


def test_nobody_can_speak_for_another(boss):
    _, what = gate(boss, 'plot', 'mcp__studio__team_say', to='story',
                   text='x', me='boss')
    assert what['me'] == 'plot'
    _, what = gate(boss, '', 'mcp__studio__team_listen')
    assert what['me'] == 'boss'


def test_a_lead_that_leads_nowhere_is_said_at_the_start(crew):
    write('lost', 'reports_to: nobody')
    with pytest.raises(ValueError, match='"lost" reports to "nobody"'):
        agents.Office(lambda c: None)


def test_two_that_lead_each_other_are_found(crew):
    write('a', 'reports_to: b')
    write('b', 'reports_to: a')
    with pytest.raises(ValueError, match='leads to no agent'):
        agents.Office(lambda c: None)


# --- Talking ----------------------------------------------------------------

def test_a_member_is_told_its_place(boss):
    lead, member = start(boss, 'story', 'plot')
    assert '- boss' in lead and '- mechanics' in lead and '- plot' in lead
    assert 'Your group' in lead and 'Your group' not in member
    assert '- voices' in member and '- mechanics' not in member
    assert start(boss, 'scout') == ['']


def test_a_message_arrives_with_the_next_action(boss):
    start(boss, 'story', 'mechanics')
    assert tell(boss, 'story', 'mechanics', 'Reveal in step 3') == 'Sent.'
    data = {'agent_id': 'id-mechanics', 'agent_type': 'mechanics'}
    out = asyncio.run(boss.after(data, '', None))['hookSpecificOutput']
    assert 'Reveal in step 3' in out['additionalContext']
    assert asyncio.run(boss.after(data, '', None)) == {}  # only once


def test_talk_across_groups_is_refused(boss):
    start(boss, 'plot', 'goals')
    with pytest.raises(ValueError, match='You may talk to: story, voices'):
        tell(boss, 'plot', 'goals')
    with pytest.raises(ValueError, match='Write it to a file'):
        tell(boss, 'plot', 'voices', 'x' * (team.LONGEST + 1))


def test_who_is_away_reads_it_later(boss):
    start(boss, 'story')
    assert 'does not work now' in tell(boss, 'story', 'mechanics', 'Later')
    boss.office.save()
    assert boss.office.saved['boss']['mail'][0]['text'] == 'Later'
    assert 'Later' in start(boss, 'mechanics')[0]


def test_nobody_leaves_with_mail(boss):
    start(boss, 'story', 'mechanics')
    tell(boss, 'story', 'mechanics', 'Wait!')
    end = {'agent_id': 'id-mechanics', 'agent_type': 'mechanics',
           'last_assistant_message': 'Report', 'stop_hook_active': False}
    out = asyncio.run(boss.helper_ends(end, '', None))
    assert 'Wait!' in out['hookSpecificOutput']['additionalContext']
    assert 'mechanics' in boss.team.at_work.values()
    tell(boss, 'story', 'mechanics', 'One more')
    # Not a second time, or two agents could keep each other for ever.
    end['stop_hook_active'] = True
    assert asyncio.run(boss.helper_ends(end, '', None)) == {}
    assert 'mechanics' not in boss.team.at_work.values()


def test_listening_ends_when_nobody_can_answer(boss):
    start(boss, 'story', 'mechanics')

    async def both():
        """One goes on; the other may still hear from it."""
        waits = [asyncio.create_task(boss.team.listen(n))
                 for n in ('story', 'mechanics')]
        done, left = await asyncio.wait(
            waits, timeout=5, return_when=asyncio.FIRST_COMPLETED)
        for task in left:
            task.cancel()
        return [task.result() for task in done]
    assert 'No message' in asyncio.run(both())[0]
    boss.team.listening.clear()

    async def answered():
        waits = asyncio.create_task(boss.team.listen('story'))
        await asyncio.sleep(.05)
        await boss.team.say('mechanics', 'story', 'Here')
        return await asyncio.wait_for(waits, 5)
    assert 'Here' in asyncio.run(answered())


def test_a_team_cannot_talk_for_ever(boss, monkeypatch):
    monkeypatch.setattr(team, 'MOST', 2)
    start(boss, 'story', 'mechanics')
    tell(boss, 'story', 'mechanics')
    tell(boss, 'mechanics', 'story')
    with pytest.raises(ValueError, match='talked enough'):
        tell(boss, 'story', 'mechanics')
    boss.team.rest()
    start(boss, 'story')
    tell(boss, 'story', 'mechanics')


# --- On the page ------------------------------------------------------------

def test_the_page_follows_the_team(crew, site):  # noqa: F811
    seen = set()
    say(site, 'team', 'boss')

    def busy():
        view = next(t for t in site.office.view()['talks']
                    if t['name'] == 'boss')
        seen.update(t['name'] for t in view['team'])
        return view['state'] == 'idle' and lines(site, 'turn', 'boss')
    until(busy)
    assert seen == set(PEOPLE) - {'other'}
    said = lines(site, 'team', 'boss')
    assert {(x['by'], x['to']) for x in said if x['how'] == 'asks'} == {
        ('Boss', 'Story'), ('Boss', 'Mechanics'), ('Story', 'Plot'),
        ('Story', 'Voices'), ('Mechanics', 'Goals')}
    assert any(x['how'] == 'reports' and x['by'] == 'Plot'
               and x['to'] == 'Story' for x in said)
    assert {x['who'] for x in lines(site, 'tool', 'boss')} >= {'Plot'}
    about = next(a for a in site.office.view()['agents']
                 if a['name'] == 'boss')
    assert {m['name'] for m in about['team']} == set(PEOPLE) - {'other'}
    assert not any(a['name'] in PEOPLE for a in site.office.view()['agents'])


def test_the_tokens_of_helpers_count(boss):
    def turn(total):
        return boss.used_by(SimpleNamespace(
            usage={'input_tokens': 5},
            model_usage=total and {'a': {'inputTokens': total},
                                   'b': {'outputTokens': 10}}))
    assert turn(90) == 100                      # a new conversation
    assert turn(120) == 30                      # the total goes on
    assert turn(None) == 5
    assert turn(130) == 10
    assert turn(40) == 5                        # it began anew
    boss.counted = None                         # from before this was kept
    assert turn(1000) == 5


def test_the_real_team_is_sound(monkeypatch):
    """The agent files of the project, without a conversation."""
    found = {a['name']: a for a in map(agents.read_agent, (
        places.HERE.parents[2] / 'agents').rglob('*.md'))}
    members = {n: a for n, a in found.items() if a['reports_to']}
    team.check(members, [n for n in found if n not in members])
    for name, about in members.items():
        assert about['title'] and about['description'] and about['prompt']
        head = next((places.HERE.parents[2] / 'agents').rglob(
            f'{name}.md')).read_text().split('---')[1]
        leads = bool(team.below(name, members))
        assert ('Agent' in head) == leads, name
        assert 'mcp__studio__team_say' in head, name
        # Every agent of the group that its lead names exists, and all are.
        if leads:
            assert all(f'`{n}`' in about['prompt']
                       for n in team.below(name, members)), name
