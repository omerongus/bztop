"""The agents of the page: each is a Claude Code conversation.

An agent is a file in .claude/agents/ (name, description, model, and how it
works). Office starts and stops them, writes down what they say, and sends
every action through rules.decide(); what is not free waits for the owner.
"""
import asyncio
import base64
import json
import re
import shutil
import threading
import time
import traceback
import uuid
from pathlib import Path

import places
import rules
import sandbox
import talk

IDLE_CLOSE = 30 * 60                            # seconds; it resumes by itself
NEVER = 7 * 24 * 3600                           # seconds a hook may wait
MESSAGE_LIMIT = 100_000_000                     # bytes; pictures are messages
STOP_WAIT = 10                                  # seconds until a stop is forced
CUT = 4000                                      # characters of a tool's result
MODELS = ('opus', 'sonnet', 'haiku')
HOUSE_RULES = """
You work inside BZTOP Studio, a page where the owner of the game talks to you.
There is no terminal: the owner sees only your messages, the pictures you show
and the questions you ask, in a narrow column beside the module "{module}".

- Start by loading your skill `{skill}`.
- Keep messages short. Lead with the result.
- To ask something, use the tool ask_owner, one decision per question, with a
  picture or something to look at in the module for each option if you can.
- To show a picture you made, use show_owner.
- Your commands run in a sandbox: they write only in the project and in
  $TMPDIR (what they write in the home folder is lost), and reach no network
  but the Python packages. Inside it, work freely. Files in .claude/skills can
  only be changed with Edit and Write. Drafts and pictures go to build/, which git ignores.
- These wait until the owner allows them: deleting outside build/ and $TMPDIR,
  anything that changes git, installing, files that decide what agents may do,
  and leaving the sandbox (only for a commit the owner asked for). If one is
  refused, do not try it another way.
- Do not commit, push or delete unless the owner asks.
- Write what must be remembered to kb/, as CLAUDE.md says: the conversation
  stays on this computer.
- Other agents may be working in the same folder. Leave their files alone.
"""


def read_agent(path):
    """An agent file: {name, title, description, model, skill, module,
    prompt}."""
    m = re.fullmatch(r'---\n(.*?)\n---\n(.*)', path.read_text(), re.S)
    if not m:
        raise ValueError(f'{path} needs a header between two lines of ---.')
    head = dict(re.findall(r'^([\w-]+):[ \t]*(.*?)[ \t]*$', m[1], re.M))
    name = head['name']
    skill = head.get('skills', '').strip('[] ').split(',')[0].strip()
    return {'name': name, 'title': head.get('title', name.capitalize()),
            'description': head.get('description', ''),
            'model': head.get('model', 'opus'), 'skill': skill,
            'prompt': m[2].strip()}


class Agent:
    """One conversation. All its methods run in the office's event loop."""

    def __init__(self, office, about):
        self.office, self.about = office, about
        self.name = about['name']
        saved = office.saved.get(self.name, {})
        self.session = saved.get('session')
        self.model = saved.get('model') or about['model']
        self.context = saved.get('context', 0)
        self.client = None
        self.reader = None
        self.state = 'idle'                     # idle, working or waiting
        self.waiting = {}                       # approval id -> its card
        self.touched = set()                    # files changed in this turn
        self.allowed = set()                    # actions allowed for good
        self.last = time.time()
        self.connecting = asyncio.Lock()

    def view(self):
        return {'name': self.name, 'title': self.about['title'],
                'description': self.about['description'],
                'module': self.about.get('module', ''), 'state': self.state,
                'model': self.model, 'context': self.context,
                'approvals': [{k: v for k, v in w.items() if k != 'future'}
                              for w in self.waiting.values()]}

    def set_state(self, state):
        self.state = state
        self.office.changed()

    def say(self, kind, **what):
        self.office.write(self.name, kind, **what)

    # --- Conversation -------------------------------------------------------

    async def send(self, text, pictures=(), attach=None, quiet=False):
        """A message of the owner. pictures: names of kept pictures. What a
        module marked may bring one more."""
        pictures = list(pictures)
        if attach and attach.get('picture'):
            try:
                talk.picture_path(attach['picture'])
                pictures.append(attach['picture'])
            except ValueError:
                pass                            # a note of another machine
        if not quiet:
            self.say('you', text=text, pictures=pictures, attach=attach)
        content = []
        if attach:
            where = attach.get('module') or self.about.get('module')
            text = (f'[In the module "{where}" the owner '
                    f'is pointing at: {attach["text"]}]\n\n{text}')
        if text.strip():
            content.append({'type': 'text', 'text': text})
        for name in pictures:
            path = talk.picture_path(name)
            content.append({'type': 'image', 'source': {
                'type': 'base64',
                'media_type': talk.PICTURES[path.suffix],
                'data': base64.b64encode(path.read_bytes()).decode()}})

        async def message():
            yield {'type': 'user', 'parent_tool_use_id': None,
                   'message': {'role': 'user', 'content': content}}
        if self.state == 'idle':
            self.set_state('working')
        try:
            await self.connect()
            await self.client.query(message())
        except Exception as e:                  # the page must show any of them
            await self.broken(e)

    async def connect(self):
        async with self.connecting:
            if self.client:
                return
            client = self.office.make_client(self)
            try:
                await client.connect()
            except Exception:
                if not self.session:
                    raise
                # The conversation is on another computer, or was deleted.
                self.say('info', text='The earlier conversation is not on '
                                      'this computer. This is a new one.')
                self.session = None
                client = self.office.make_client(self)
                await client.connect()
            self.client = client
            self.reader = asyncio.create_task(self.read(client))

    async def read(self, client):
        """Listens until the conversation is closed."""
        try:
            async for message in client.receive_messages():
                self.last = time.time()
                self.hear(message)
            error = 'Claude Code ended.'
        except asyncio.CancelledError:
            raise
        except Exception as e:
            error = e
        if self.client is client:
            await self.broken(error)

    async def broken(self, error):
        self.say('error', text=f'{error}' or type(error).__name__)
        await self.close()

    async def close(self):
        """Ends the process. The conversation resumes with the next message."""
        client, self.client = self.client, None
        self.refuse_all('The conversation was closed.')
        if client:
            try:
                await asyncio.wait_for(client.disconnect(), STOP_WAIT)
            except Exception:
                traceback.print_exc()
        if self.reader and self.reader is not asyncio.current_task():
            self.reader.cancel()
            await asyncio.wait([self.reader], timeout=STOP_WAIT)
        self.touched.clear()
        self.set_state('idle')

    async def stop(self):
        """Stops the work, not the conversation."""
        if self.state == 'idle':
            return
        self.refuse_all('The owner stopped this.')
        if self.client:
            try:
                await asyncio.wait_for(self.client.interrupt(), STOP_WAIT)
            except Exception:
                await self.close()
                self.say('info', text='Stopped.')

    async def fresh(self):
        """Forgets the conversation and starts a new one."""
        await self.close()
        self.session, self.context = None, 0
        self.allowed.clear()
        self.office.save()
        self.say('info', text='New conversation. The agent remembers only '
                              'what is in the project.')

    async def set_model(self, model):
        if model not in MODELS:
            raise ValueError(f'Models: {", ".join(MODELS)}.')
        self.model = model
        if self.client:
            await self.client.set_model(model)
        self.office.save()
        self.office.changed()

    def hear(self, message):
        """Writes down one message of Claude Code."""
        kind = type(message).__name__
        nested = getattr(message, 'parent_tool_use_id', None)
        if kind == 'StreamEvent' and not nested:
            delta = message.event.get('delta') or {}
            if delta.get('type') == 'text_delta':
                self.office.tell({'type': 'typing', 'agent': self.name,
                                  'text': delta['text']})
        elif kind == 'AssistantMessage':
            for block in message.content:
                name = type(block).__name__
                if name == 'TextBlock' and block.text.strip() and not nested:
                    self.say('agent', text=block.text)
                elif name == 'ToolUseBlock' and 'mcp__studio__' \
                        not in block.name and block.name != 'AskUserQuestion':
                    self.say('tool', id=block.id, tool=block.name,
                             text=action_text(block.name, block.input))
            usage = getattr(message, 'usage', None)
            if usage and not nested:
                self.context = sum(usage.get(k) or 0 for k in (
                    'input_tokens', 'cache_read_input_tokens',
                    'cache_creation_input_tokens', 'output_tokens'))
            if getattr(message, 'error', None):
                self.say('error', text=str(message.error))
        elif kind == 'UserMessage' and isinstance(message.content, list):
            for block in message.content:
                if type(block).__name__ == 'ToolResultBlock':
                    self.say('result', id=block.tool_use_id,
                             bad=bool(block.is_error),
                             text=result_text(block.content))
        elif kind == 'SystemMessage' and message.subtype == 'init':
            self.keep_session(message.data.get('session_id'))
        elif kind == 'RateLimitEvent':
            self.office.limits(message.rate_limit_info)
        elif kind == 'ResultMessage':
            self.keep_session(message.session_id)
            if message.subtype == 'error_during_execution':
                self.say('info', text='Stopped.')
            elif message.is_error:
                self.say('error', text=message.result or message.subtype)
            self.touched.clear()
            self.office.save()
            self.set_state('idle')

    def keep_session(self, session):
        if session and session != self.session:
            self.session = session
            self.office.save()
        if self.state == 'idle':
            self.set_state('working')

    # --- Permission ---------------------------------------------------------

    async def gate(self, data, tool_use_id, context):
        """Claude Code asks this before every action."""
        tool, what = data['tool_name'], data.get('tool_input') or {}
        verdict, why = rules.decide(tool, what, places.ROOT,
                                    self.office.taken(self))
        if tool == 'AskUserQuestion':
            verdict, why = rules.ASK, ''        # answered in may()
        elif verdict == rules.ASK and fingerprint(tool, what) in self.allowed:
            verdict, why = rules.ALLOW, ''
        if verdict == rules.ALLOW and tool in rules.WRITE:
            self.touched.add(str(rules.inside(what[rules.WRITE[tool]],
                                              places.ROOT)))
        return {'hookSpecificOutput': {
            'hookEventName': 'PreToolUse', 'permissionDecision': verdict,
            'permissionDecisionReason': why}}

    async def may(self, tool, what, context):
        """Asks the owner. (True, new input or None) or (False, reason)."""
        if tool == 'AskUserQuestion':
            answers = {}
            for q in what['questions']:
                options = [{'title': o['label'],
                            'detail': o.get('description', '')}
                           for o in q['options']]
                answers[q['question']] = await self.ask(q['question'], options)
            return True, {**what, 'answers': answers}
        _, why = rules.decide(tool, what, places.ROOT, self.office.taken(self))
        card = {'id': uuid.uuid4().hex, 'tool': tool,
                'text': action_text(tool, what, full=True), 'why': why,
                'repeat': can_repeat(tool, what),
                'future': asyncio.get_running_loop().create_future()}
        self.waiting[card['id']] = card
        self.set_state('waiting')
        try:
            allowed, always, reason = await card['future']
        finally:
            self.waiting.pop(card['id'], None)
            if self.client and not self.waiting:
                self.set_state('working')
        if not allowed:
            return False, 'The owner refused this' + (
                f': {reason}' if reason else '.')
        if always and can_repeat(tool, what):
            self.allowed.add(fingerprint(tool, what))
        if tool in rules.WRITE and (
                where := rules.inside(what[rules.WRITE[tool]], places.ROOT)):
            self.touched.add(str(where))
        return True, None

    def approve(self, number, allowed, always=False, reason=''):
        card = self.waiting.get(number)
        if card is None or card['future'].done():
            raise ValueError('This is no longer waiting.')
        self.decided(card, allowed, always, reason)

    def decided(self, card, allowed, always, reason):
        self.say('approval', tool=card['tool'], text=card['text'],
                 allowed=allowed, reason=reason)
        card['future'].set_result((allowed, always, reason))

    def refuse_all(self, reason):
        for card in list(self.waiting.values()):
            if not card['future'].done():
                self.decided(card, False, False, reason)
        for number, (agent, future) in list(self.office.asking.items()):
            if agent is self and not future.done():
                future.cancel()

    # --- What the agent can do on the page ----------------------------------

    async def ask(self, text, options, module=''):
        """Puts a question on the page and waits for the answer's text."""
        number = talk.add_question(self.name, text, options,
                                   module or self.about.get('module', ''))
        future = asyncio.get_running_loop().create_future()
        self.office.asking[number] = self, future
        self.set_state('waiting')
        self.office.talk_changed()
        try:
            return await future
        except asyncio.CancelledError:
            return 'No answer: the owner stopped this. Do not go on.'
        finally:
            self.office.asking.pop(number, None)
            if self.client:                     # not if it was closed
                self.set_state('working')

    async def show(self, picture='', text='', show=None):
        name = talk.keep_picture(places.ROOT / picture) if picture else ''
        self.say('show', picture=name, text=text, show=show,
                 module=self.about.get('module', ''))
        return 'The owner can see it.'


class Office:
    """All agents, and what everybody who watches the page is told."""

    def __init__(self, make_client):
        self._make = make_client
        self.loop = asyncio.new_event_loop()
        self.saved = self._load()
        self.asking = {}                        # question -> (agent, future)
        self.limit = None                       # a warning about usage limits
        self.screen = sandbox.Screen()          # starts when it is needed
        self.watchers = set()
        self.guard = threading.Lock()
        self.agents = {}
        for path in sorted(places.AGENTS.glob('*.md')):
            about = read_agent(path)
            self.agents[about['name']] = Agent(self, about)
        threading.Thread(target=self._run, daemon=True).start()

    def _run(self):
        asyncio.set_event_loop(self.loop)
        self.loop.create_task(self._close_idle())
        self.loop.run_forever()

    def do(self, coroutine, wait=None):
        """Runs a coroutine of an agent from another thread."""
        future = asyncio.run_coroutine_threadsafe(coroutine, self.loop)
        return future.result(wait) if wait else future

    def call(self, function, *args):
        async def run():
            return function(*args)
        return self.do(run(), wait=STOP_WAIT)

    def agent(self, name):
        if name not in self.agents:
            raise ValueError(f'There is no agent "{name}". Agents: '
                             f'{", ".join(self.agents)}.')
        return self.agents[name]

    def make_client(self, agent):
        return self._make(agent)

    async def _close_idle(self):
        while True:
            await asyncio.sleep(60)
            for a in self.agents.values():
                if (a.client and a.state == 'idle'
                        and time.time() - a.last > IDLE_CLOSE):
                    await a.close()

    def close(self):
        async def all_of_them():
            for a in self.agents.values():
                if a.client:
                    await a.close()
        self.do(all_of_them(), wait=30)
        self.screen.stop()

    def taken(self, me):
        """{file: agent} of what the others are changing."""
        return {f: a.about['title'] for a in self.agents.values()
                if a is not me for f in a.touched}

    def answered(self, question):
        """An answer arrived: to the agent that waits for it, or, if its
        conversation was closed meanwhile, as a message."""
        text = talk.answer_text(question)
        agent, future = self.asking.get(question['id'], (None, None))
        if future and not future.done():
            future.set_result(text)
        elif question['agent'] in self.agents:
            self.loop.create_task(self.agents[question['agent']].send(
                f'My answer to your question "{question["text"]}": {text}'))
        else:
            return                              # `studio.py wait` tells it
        talk_read(question['id'])

    def limits(self, info):
        self.limit = None if info.status == 'allowed' else {
            'status': info.status, 'resets_at': info.resets_at}
        self.changed()

    # --- Memory of this computer --------------------------------------------

    def _load(self):
        path = places.LOCAL / 'agents.json'
        return json.loads(path.read_text()) if path.exists() else {}

    def save(self):
        self.saved = {a.name: {'session': a.session, 'model': a.model,
                               'context': a.context}
                      for a in self.agents.values()}
        places.write(places.LOCAL / 'agents.json', self.saved)

    def write(self, agent, kind, **what):
        """One line of a conversation, in its file and on the page."""
        line = {'kind': kind, 'time': int(time.time()), **what}
        path = places.LOCAL / f'{agent}.jsonl'
        path.parent.mkdir(parents=True, exist_ok=True)
        with open(path, 'a') as f:
            f.write(json.dumps(line, ensure_ascii=False) + '\n')
        self.tell({'type': 'line', 'agent': agent, 'line': line})

    def history(self, agent, last=300):
        path = places.LOCAL / f'{self.agent(agent).name}.jsonl'
        if not path.exists():
            return []
        return [json.loads(x) for x in path.read_text().splitlines()[-last:]]

    # --- Who watches --------------------------------------------------------

    def tell(self, event):
        with self.guard:
            for queue in self.watchers:
                queue.put(event)

    def changed(self):
        self.tell({'type': 'agents', 'agents': self.view(),
                   'limit': self.limit})

    def talk_changed(self):
        self.tell({'type': 'talk', 'talk': talk.load()})

    def view(self):
        return [a.view() for a in self.agents.values()]


def talk_read(number):
    with talk.changing() as t:
        talk.find(t['questions'], number)['read'] = True


# These ask every time, also after "don't ask again".
EVERY_TIME = re.compile(r'\b(rm|rmdir|unlink|shred|delete|push|install|reset|'
                        r'clean|restore|checkout|sudo|pkill|kill|dd|mv)\b')


def can_repeat(tool, what):
    return tool == 'Bash' and not EVERY_TIME.search(what.get('command', ''))


def fingerprint(tool, what):
    return tool, json.dumps({k: v for k, v in what.items()
                             if k != 'description'}, sort_keys=True)


def action_text(tool, what, full=False):
    """An action in one line, or all of it for an approval."""
    if tool == 'Bash':
        text = what.get('command', '')
    elif tool in rules.WRITE or tool in rules.READ:
        text = what.get('file_path') or what.get('notebook_path') or ''
        try:
            text = str(Path(text).relative_to(places.ROOT))
        except ValueError:
            pass
        if full:
            for key in ('old_string', 'new_string', 'content'):
                if what.get(key):
                    text += f'\n\n{key.replace("_string", "")}:\n{what[key]}'
    else:
        text = json.dumps(what, ensure_ascii=False)
    return text[:CUT] if full else text.splitlines()[0][:200] if text else ''


def result_text(content):
    if isinstance(content, list):
        content = '\n'.join(c.get('text', f'({c.get("type")})')
                            for c in content)
    return (content or '')[:CUT]


# --- The real thing ---------------------------------------------------------

def claude(agent):
    """A conversation with Claude Code, through the Agent SDK."""
    import claude_agent_sdk as sdk

    async def may(tool, what, context):
        allowed, extra = await agent.may(tool, what, context)
        if allowed:
            return sdk.PermissionResultAllow(updated_input=extra)
        return sdk.PermissionResultDeny(message=extra)

    def text(words):
        return {'content': [{'type': 'text', 'text': words}]}

    async def careful(work):
        """An agent's mistake goes back to the agent, not to the owner."""
        try:
            return text(await work)
        except (ValueError, KeyError, TypeError) as e:
            return {**text(f'{e}'), 'is_error': True}

    show = {'type': 'object', 'description': 'What the module should display '
            'when the owner clicks on it; its keys are in your skill.'}
    picture = {'type': 'string', 'description': 'Path of a picture, from the '
               'project folder.'}

    @sdk.tool('ask_owner', 'Ask the owner one thing and wait for the answer. '
              'Without options the owner writes the answer.', {
                  'type': 'object', 'required': ['text'], 'properties': {
                      'text': {'type': 'string'},
                      'options': {'type': 'array', 'items': {
                          'type': 'object', 'required': ['title'],
                          'properties': {'title': {'type': 'string'},
                                         'detail': {'type': 'string'},
                                         'picture': picture,
                                         'show': show}}}}})
    async def ask_owner(a):
        options = [dict(o, picture=str(places.ROOT / o['picture']))
                   if o.get('picture') else o for o in a.get('options') or []]
        return await careful(agent.ask(a['text'], options))

    @sdk.tool('show_owner', 'Show the owner a picture, or something in the '
              'module, with a line of text.', {
                  'type': 'object', 'properties': {
                      'text': {'type': 'string'}, 'picture': picture,
                      'show': show}})
    async def show_owner(a):
        return await careful(agent.show(a.get('picture', ''),
                                        a.get('text', ''), a.get('show')))

    about = agent.about
    return sdk.ClaudeSDKClient(sdk.ClaudeAgentOptions(
        cwd=places.ROOT, cli_path=shutil.which('claude'), model=agent.model,
        resume=agent.session, setting_sources=['user', 'project'],
        system_prompt={
            'type': 'preset', 'preset': 'claude_code',
            'append': about['prompt'] + '\n' + HOUSE_RULES.format(
                module=about.get('module') or '-', skill=about['skill'])},
        hooks={'PreToolUse': [sdk.HookMatcher(hooks=[agent.gate],
                                              timeout=NEVER)]},
        can_use_tool=may, include_partial_messages=True,
        mcp_servers={'studio': sdk.create_sdk_mcp_server(
            'studio', tools=[ask_owner, show_owner])},
        sandbox=sandbox.settings(),
        strict_mcp_config=True, max_buffer_size=MESSAGE_LIMIT,
        env={'MCP_TOOL_TIMEOUT': str(NEVER * 1000),
             'STUDIO_AGENT': agent.name,
             'STUDIO_DISPLAY': agent.office.screen.start()}))
