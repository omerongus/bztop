"""Tests of the studio with the stand-in agent: no tokens, no network.

uv run --with pytest pytest .claude/skills/studio/tests
"""
import base64
import http.client
import json
import sys
import threading
import time
from http.server import ThreadingHTTPServer
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
import agents  # noqa: E402
import places  # noqa: E402
import stand_in  # noqa: E402
import studio  # noqa: E402
import talk  # noqa: E402

PIXEL = base64.b64decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWj'
    'R9awAAAABJRU5ErkJggg==')
MODULE = '''
import json
N = {"n": 0}
def more(q):
    N["n"] += 1
    return N
def bad(q):
    raise ValueError("Not like this.")
GET = {"echo": lambda q: q, "raw": lambda q: (b"abc", "text/plain")}
POST = {"more": more, "bad": bad}
'''


@pytest.fixture
def game(monkeypatch, tmp_path):
    """A project with two agents and one module."""
    root = tmp_path / 'game'
    monkeypatch.setattr(places, 'ROOT', root)
    monkeypatch.setattr(places, 'SKILLS', root / '.claude/skills')
    monkeypatch.setattr(places, 'AGENTS', root / '.claude/agents')
    monkeypatch.setattr(places, 'TALK', root / 'docs/studio/talk.json')
    monkeypatch.setattr(places, 'LOCAL', root / '.studio')
    places.AGENTS.mkdir(parents=True)
    for name in ('one', 'two'):
        (places.AGENTS / f'{name}.md').write_text(
            f'---\nname: {name}\ndescription: Agent {name}\nmodel: haiku\n'
            'skills: maps\n---\nYou draw maps.\n')
    folder = places.SKILLS / 'maps/module'
    folder.mkdir(parents=True)
    (folder / 'module.toml').write_text('title = "Maps"\nagent = "one"\n')
    (folder / 'module.py').write_text(MODULE)
    (folder / 'page.js').write_text('export default () => {}')
    return root


@pytest.fixture
def site(game):
    s = studio.Studio(stand_in.StandIn)
    server = ThreadingHTTPServer(('127.0.0.1', 0), studio.handler(s))
    server.daemon_threads = True
    threading.Thread(target=server.serve_forever, daemon=True).start()
    s.port = server.server_port
    yield s
    server.shutdown()
    s.close()


def call(site, path, body=None, **headers):
    c = http.client.HTTPConnection('localhost', site.port, timeout=20)
    if body is not None:
        headers = {'X-Studio': 'yes', **headers}
    c.request('GET' if body is None else 'POST', path,
              None if body is None else json.dumps(body), headers)
    r = c.getresponse()
    data = r.read()
    return r.status, json.loads(data) if 'json' in r.headers[
        'Content-Type'] else data


def until(check, limit=8):
    end = time.time() + limit
    while time.time() < end:
        if found := check():
            return found
        time.sleep(.02)
    raise AssertionError('It did not happen')


def say(site, text, agent='one', **more):
    status, out = call(site, '/send', {'agent': agent, 'text': text, **more})
    assert status == 200, out


def lines(site, kind, agent='one'):
    return [x for x in site.office.history(agent) if x['kind'] == kind]


def state(site, agent='one'):
    return site.office.talks[agent].state


# --- Conversation -----------------------------------------------------------

def test_a_message_gets_an_answer_and_both_are_kept(site):
    say(site, 'hello')
    until(lambda: lines(site, 'agent'))
    assert lines(site, 'you')[0]['text'] == 'hello'
    assert lines(site, 'agent')[0]['text'] == 'You said: **hello**'
    until(lambda: state(site) == 'idle')
    assert lines(site, 'agent', 'two') == []


def test_the_conversation_goes_on_after_a_restart(site):
    say(site, 'hello')
    until(lambda: lines(site, 'agent') and state(site) == 'idle')
    session = site.office.talks['one'].session
    again = agents.Office(stand_in.StandIn)
    assert session and again.talks['one'].session == session
    assert again.talks['two'].session is None


def test_what_the_owner_points_at_goes_with_the_message(site):
    say(site, 'here', attach={'text': 'the north bridge', 'data': {'x': 1},
                              'module': 'maps'})
    until(lambda: lines(site, 'agent'))
    assert lines(site, 'you')[0]['attach']['data'] == {'x': 1}
    text = [m for m in lines(site, 'agent')][0]['text']
    assert text == 'You said: **here**'         # the stand-in drops the rest


def test_pictures_are_kept_and_shown(site):
    url = 'data:image/png;base64,' + base64.b64encode(PIXEL).decode()
    say(site, 'look', pictures=[url])
    name = until(lambda: lines(site, 'you'))[0]['pictures'][0]
    assert call(site, f'/picture?name={name}') == (200, PIXEL)
    assert call(site, '/picture?name=../talk.json')[0] == 400
    assert call(site, '/send', {'agent': 'one', 'text': 'x', 'pictures': [
        'data:text/html;base64,aa']})[0] == 400


def test_what_a_module_marked_brings_its_picture(site, tmp_path):
    (tmp_path / 'a.png').write_bytes(PIXEL)
    name = talk.keep_picture(tmp_path / 'a.png')
    say(site, 'here', attach={'text': 'a spot', 'picture': name})
    assert until(lambda: lines(site, 'you'))[0]['pictures'] == [name]
    say(site, 'there', attach={'text': 'a spot', 'picture': '0' * 12 + '.png'})
    until(lambda: len(lines(site, 'agent')) == 2)
    assert lines(site, 'you')[1]['pictures'] == []


def test_stop_ends_the_work_but_not_the_conversation(site):
    say(site, 'slow')
    until(lambda: state(site) == 'working')
    session = until(lambda: site.office.talks['one'].client).session
    call(site, '/stop', {'agent': 'one'})
    until(lambda: state(site) == 'idle')
    assert not lines(site, 'error')
    say(site, 'hello')
    until(lambda: lines(site, 'agent'))
    assert site.office.talks['one'].session == session


def test_a_crash_is_told_and_the_next_message_works(site):
    say(site, 'crash')
    until(lambda: lines(site, 'error') and state(site) == 'idle')
    say(site, 'hello')
    until(lambda: lines(site, 'agent'))


def test_a_new_conversation_forgets(site):
    say(site, 'hello')
    until(lambda: lines(site, 'agent') and state(site) == 'idle')
    old = site.office.talks['one'].session
    call(site, '/fresh', {'agent': 'one'})
    until(lambda: site.office.talks['one'].session is None)
    say(site, 'hello')
    until(lambda: site.office.talks['one'].session)
    assert site.office.talks['one'].session != old


def test_mistakes_are_explained(site):
    assert call(site, '/send', {'agent': 'nobody', 'text': 'x'})[0] == 400
    assert call(site, '/send', {'agent': 'one', 'text': ' '})[0] == 400
    assert call(site, '/model', {'agent': 'one', 'model': 'x'})[0] == 400
    assert call(site, '/nothing', {})[0] == 400


# --- Permission -------------------------------------------------------------

@pytest.fixture
def asking(site):
    """Automatic mode is off."""
    assert call(site, '/set', {'name': 'automatic', 'value': False})[0] == 200


def card(site, agent='one'):
    return until(lambda: site.office.talks[agent].view()['approvals'])[0]


def test_free_actions_do_not_ask(site):
    say(site, 'run ls')
    until(lambda: lines(site, 'agent'))
    assert lines(site, 'agent')[0]['text'] == 'It ran.'
    assert not lines(site, 'approval')


@pytest.mark.parametrize('allowed', [True, False])
def test_other_actions_wait_for_the_owner(asking, site, allowed):
    say(site, 'run rm x')
    c = card(site)
    assert c['text'] == 'rm x' and c['why'] and not c['repeat']
    time.sleep(.2)
    assert state(site) == 'waiting' and not lines(site, 'result')
    call(site, '/approve', {'agent': 'one', 'id': c['id'], 'allowed': allowed,
                            'always': True, 'reason': 'because'})
    until(lambda: lines(site, 'agent'))
    assert lines(site, 'result')[0]['bad'] is not allowed
    assert allowed or 'because' in lines(site, 'result')[0]['text']
    assert call(site, '/approve', {'agent': 'one', 'id': c['id'],
                                   'allowed': True})[0] == 400
    until(lambda: state(site) == 'idle')
    say(site, 'run rm x')                       # deleting asks every time
    card(site)


def test_allowing_for_good_is_for_exactly_that_command(asking, site):
    say(site, 'run gh pr list')
    call(site, '/approve', {'agent': 'one', 'id': card(site)['id'],
                            'allowed': True, 'always': True})
    until(lambda: state(site) == 'idle')
    say(site, 'run gh pr list')
    until(lambda: len(lines(site, 'agent')) == 2)
    say(site, 'run gh pr view 1')
    card(site)


def test_stop_refuses_what_was_waiting(asking, site):
    say(site, 'run rm x')
    card(site)
    call(site, '/stop', {'agent': 'one'})
    until(lambda: state(site) == 'idle')
    assert not lines(site, 'approval')[0]['allowed']


def test_an_agent_without_a_copy_does_not_change_the_game(asking, site):
    say(site, 'write units/a.gd')
    assert 'does not change the game' in card(site)['why']


def test_two_agents_do_not_change_the_same_file(asking, site):
    site.office.talks['two'].touched.add('kb/a.md')
    say(site, 'write kb/a.md')
    assert 'Two is changing' in card(site)['why']


def test_automatic_mode_leaves_it_to_claude_code(site):
    assert site.office.view()['settings'] == {'automatic': True}
    say(site, 'run rm x')                       # the stand-in judges: fine
    until(lambda: lines(site, 'agent'))
    assert lines(site, 'agent')[0]['text'] == 'It ran.'
    assert not lines(site, 'approval')


def test_automatic_mode_keeps_the_folders_apart(site):
    """Nobody waits, but nobody writes where they should not either."""
    say(site, 'write units/a.gd')
    until(lambda: lines(site, 'agent'))
    result = lines(site, 'result')[0]
    assert result['bad'] and 'does not change the game' in result['text']


def test_what_cannot_be_taken_back_waits_also_then(site):
    say(site, 'run git push')
    assert card(site)['grave']


def test_switching_lets_go_on_what_waits(asking, site):
    say(site, 'run rm x')
    card(site)
    say(site, 'run git push', 'two')
    card(site, 'two')
    call(site, '/set', {'name': 'automatic', 'value': True})
    until(lambda: lines(site, 'agent'))
    assert site.office.talks['one'].client.mode == 'auto'
    assert card(site, 'two')['grave']           # this one still waits
    assert agents.settings.load()['automatic'] is True
    assert call(site, '/set', {'name': 'automatic', 'value': 1})[0] == 400
    assert call(site, '/set', {'name': 'other', 'value': True})[0] == 400


def test_what_the_rules_allow_never_reaches_the_owner(asking, site):
    """Claude Code asks for every edit in .claude/, whatever the hook says."""
    c = site.office.talks['one']
    assert site.office.do(c.may('Edit', {'file_path': 'kb/a.md'}, None),
                          wait=5) == (True, None)
    assert not c.waiting


# --- Questions and notes ----------------------------------------------------

def open_question(site):
    return until(lambda: [q for q in talk.load()['questions']
                          if not q['answered']])[0]


def test_a_question_waits_and_its_answer_goes_on(site):
    say(site, 'ask')
    q = open_question(site)
    assert state(site) == 'waiting'
    call(site, '/answer', {'id': q['id'], 'choice': 1, 'comment': 'nicer'})
    until(lambda: lines(site, 'agent'))
    assert lines(site, 'agent')[0]['text'] == \
        'You chose: Green. Comment: nicer'
    assert call(site, '/answer', {'id': q['id'], 'choice': 0,
                                  'comment': ''})[0] == 400


def test_closing_while_a_question_waits_leaves_nobody_working(site):
    say(site, 'ask')
    q = open_question(site)
    call(site, '/fresh', {'agent': 'one'})
    time.sleep(.3)
    assert state(site) == 'idle'
    call(site, '/answer', {'id': q['id'], 'choice': 0, 'comment': ''})
    until(lambda: [x for x in lines(site, 'you') if 'Red' in x['text']])


def test_an_answer_after_a_restart_arrives_as_a_message(site):
    n = talk.add_question('one', 'Which?', ['A', 'B'])
    call(site, '/answer', {'id': n, 'choice': 0, 'comment': ''})
    until(lambda: lines(site, 'agent'))
    assert 'My answer to your question "Which?": A' in \
        lines(site, 'you')[0]['text']
    assert talk.news() == []


def test_an_agent_in_a_terminal_gets_its_answer(site):
    n = talk.add_question('terminal', 'Which?', ['A', 'B'])
    call(site, '/answer', {'id': n, 'choice': None, 'comment': 'neither'})
    assert talk.wait() == [
        f'Answer to question {n} "Which?": none of these: neither']


def test_notes_wait_and_can_be_sent(site):
    call(site, '/note', {'agent': 'one', 'text': 'later'})
    assert not lines(site, 'you')
    assert 'later' in talk.news()[0] and talk.news() == []
    call(site, '/send-note', {'id': 1})
    assert until(lambda: lines(site, 'you'))[0]['text'] == 'later'
    call(site, '/done', {'id': 1, 'done': True})
    assert talk.load()['notes'][0]['done']


# --- Modules ----------------------------------------------------------------

def test_a_module_is_found_and_answers(site):
    s = call(site, '/state')[1]
    assert s['modules'] == [{'name': 'maps', 'title': 'Maps', 'agent': 'one'}]
    assert s['agents'][0]['module'] == 'maps'
    assert call(site, '/m/maps/echo?x=2') == (200, {'x': '2'})
    assert call(site, '/m/maps/raw') == (200, b'abc')
    assert call(site, '/m/maps/more', {}) == (200, {'n': 1})
    assert call(site, '/m/maps/bad', {}) == (400, {'error': 'Not like this.'})
    assert call(site, '/m/maps/none')[0] == 400
    assert call(site, '/m/other/echo')[0] == 400
    assert call(site, '/m/maps/page.js')[1] == b'export default () => {}'


def test_a_module_starts_again_when_its_code_changes(site):
    call(site, '/m/maps/more', {})
    path = places.SKILLS / 'maps/module/module.py'
    path.write_text(MODULE.replace('+= 1', '+= 10'))
    assert call(site, '/m/maps/more', {}) == (200, {'n': 10})
    path.write_text('nonsense(')
    status, out = call(site, '/m/maps/more', {})
    assert status == 400 and 'SyntaxError' in out['error']
    path.write_text(MODULE)
    assert call(site, '/m/maps/more', {}) == (200, {'n': 1})


# --- Who may talk to the server ---------------------------------------------

def test_other_web_sites_are_refused(site):
    body = {'agent': 'one', 'text': 'run ls'}
    for headers in ({'Origin': 'http://evil.example'},
                    {'Host': 'evil.example:80'}, {'X-Studio': 'no'}):
        assert call(site, '/send', body, **headers)[0] == 403
    assert call(site, '/state', Host='evil.example:80')[0] == 403
    assert not lines(site, 'you')


def test_only_the_files_of_the_page_are_served(site):
    assert call(site, '/page/studio.js')[0] == 200
    for path in ('/page/../studio.py', '/page/%2e%2e/studio.py',
                 '/m/maps/module.toml', '/page/'):
        assert call(site, path)[0] in (400, 404)


# --- Time, tokens and desktop notes -----------------------------------------

def test_a_turn_ends_with_its_time_and_tokens(site):
    say(site, 'hello')
    turn = until(lambda: lines(site, 'turn'))[0]
    assert turn['tokens'] == 300 and turn['seconds'] >= 0   # as in stand_in.py
    now = site.office.view()
    assert now['today'] == {'one': 300}
    assert next(t for t in now['talks'] if t['name'] == 'one')['tokens'] == 300


def test_tokens_read_again_from_the_cache_do_not_count():
    assert agents.spent({'input_tokens': 1, 'cache_creation_input_tokens': 2,
                         'output_tokens': 4, 'cache_read_input_tokens': 9,
                         'service_tier': 'standard'}) == 7
    assert agents.spent(None) == 0


def test_a_new_conversation_can_start_from_notes(site):
    say(site, 'hello')
    until(lambda: lines(site, 'turn'))
    until(lambda: state(site) == 'idle')
    before = site.office.talks['one'].session
    assert call(site, '/renew', {'agent': 'one'})[0] == 200
    notes = until(lambda: lines(site, 'handover'))[0]['text']
    until(lambda: state(site) == 'idle')
    assert notes not in [x['text'] for x in lines(site, 'agent')]
    talk_ = site.office.talks['one']
    assert talk_.context == 0 and talk_.session != before
    assert talk_.handover == notes              # goes with the next message
    say(site, 'and now')
    until(lambda: len(lines(site, 'agent')) == 2)
    assert talk_.handover == ''


def test_notes_need_a_conversation(site):
    assert call(site, '/renew', {'agent': 'one'})[0] == 400


@pytest.fixture
def told(site, monkeypatch):
    """What the desktop would show."""
    shown = []
    site.office.desktop.address = 'http://localhost/'
    monkeypatch.setattr(site.office.desktop, 'show',
                        lambda *what: shown.append(what))
    return shown


def test_the_desktop_tells_when_the_owner_is_needed(site, told):
    say(site, 'hello')
    title, text, link = until(lambda: told)[0]
    assert 'answered' in title and link == 'http://localhost/#one'
    until(lambda: state(site) == 'idle')
    say(site, 'ask')
    open_question(site)
    until(lambda: any('asks' in t[0] for t in told))


def test_the_desktop_is_silent_while_the_page_is_in_front(site, told):
    call(site, '/looking', {'page': 'a', 'front': True})
    say(site, 'hello')
    until(lambda: lines(site, 'turn'))
    call(site, '/looking', {'page': 'a', 'front': False})
    assert not told
    site.office.desktop.tell('now')
    until(lambda: told)
