"""The agents of the page, and the conversations with them.

An agent is a file in .claude/agents/ (name, description, model, and how it
works). An agent with `copy: yes` changes the game: every piece of work is a
job (jobs.py) with a copy of the project and a conversation of its own. The
others have one conversation, in the owner's folder.

Office starts and stops the conversations, writes down what is said, and sends
every action through rules.decide(); what is not free waits for the owner.
"""
import asyncio
import base64
import json
import os
import re
import shutil
import threading
import time
import traceback
import uuid
from pathlib import Path

import jobs
import notify
import places
import plans
import rules
import sandbox
import settings
import talk
import team

IDLE_CLOSE = 30 * 60                            # seconds; it resumes by itself
NEVER = 7 * 24 * 3600                           # seconds a hook may wait
MESSAGE_LIMIT = 100_000_000                     # bytes; pictures are messages
STOP_WAIT = 10                                  # seconds until a stop is forced
SHOWN = 15                                      # finished jobs on the page
CUT = 4000                                      # characters of a tool's result
JOBS_AT_ONCE = int(os.environ.get('STUDIO_JOBS', 2))  # they need memory
# What agents without a copy may write in the owner's folder.
NOTEBOOK = ('TODO.md', 'kb', 'runs', 'build')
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
- These may be refused, or wait for the owner, who may be away for hours:
  deleting outside build/ and $TMPDIR, anything that changes git, installing,
  files that decide what agents may do, and leaving the sandbox (only for a
  commit the owner asked for). Do without them where you can. If one is
  refused, do not try it another way.
- To search the project widely, use the helper agent `scout`: it is cheap and
  keeps your own memory free. Read the lines it names yourself.
- If the next step is work for another agent, use propose_work: the owner sees
  it as a plan and starts it.
- Write what must be remembered to kb/, as CLAUDE.md says: the conversation
  stays on this computer.
{place}"""
HAND_OVER = """This conversation has grown long, so a new one will continue it.
Write what the new one must know, and nothing else: the goal, what the owner
decided, what is done and checked, what is left, the files that matter and what
failed. It sees the project and kb/, but nothing that was said here."""
IN_A_COPY = """- This conversation is one job. You work in a copy of the project made for it,
  {root}; the owner's folder and other jobs are not affected.
- Do not commit: the studio saves the copy after every turn.
- When the work is done and checked, use the tool finish. The studio then runs
  the tests and a reviewer reads the changes. What they find comes back to you;
  after that the owner sees the job and accepts it as one commit.
"""
IN_THE_FOLDER = """- You work in the owner's folder. You do not change the game: you may write
  only {only}. If the game must change, use propose_work.
- Do not commit, push or delete unless the owner asks.
"""


def read_agent(path):
    """An agent file: {name, title, description, model, skill, more, copy,
    module, reports_to, prompt}. more: skills it needs only now and then.
    reports_to: the agent that leads it, see team.py."""
    m = re.fullmatch(r'---\n(.*?)\n---\n(.*)', path.read_text(), re.S)
    if not m:
        raise ValueError(f'{path} needs a header between two lines of ---.')
    head = dict(re.findall(r'^([\w-]+):[ \t]*(.*?)[ \t]*$', m[1], re.M))
    name = head['name']
    skill, *more = [s.strip() for s in
                    head.get('skills', '').strip('[] ').split(',')]
    return {'name': name, 'title': head.get('title', name.capitalize()),
            'description': head.get('description', ''),
            'model': head.get('model', 'opus'), 'skill': skill, 'more': more,
            'module': head.get('module', ''),
            'order': int(head.get('order', 100)),
            'helper': head.get('helper') == 'yes',
            'reports_to': head.get('reports_to', ''),
            'copy': head.get('copy') == 'yes', 'prompt': m[2].strip()}


class Conversation:
    """One conversation with an agent: about a job, in the copy of that job, or
    the standing one of an agent that does not change the game, in the owner's
    folder. All its methods run in the office's event loop."""

    offers = ('ask_owner', 'show_owner', 'propose_work', 'finish')

    @property
    def automatic(self):
        return self.office.settings['automatic']

    def __init__(self, office, about, job=None, name=''):
        self.office, self.about, self.job = office, about, job
        self.name = name or (job['id'] if job else about['name'])
        self.root = Path(job['folder']) if job else places.ROOT
        self.only = () if job else NOTEBOOK
        saved = office.saved.get(self.name, {})
        self.session = saved.get('session')
        self.model = saved.get('model') or about['model']
        self.context = saved.get('context', 0)
        self.tokens = saved.get('tokens', 0)    # used so far, see spent()
        # The total of Claude Code at the last turn; None: it was not kept.
        self.counted = saved.get('counted', None if self.session else 0)
        self.team = team.Team(self, office.members, saved.get('mail', ()),
                              saved.get('known', ()))
        self.handover = saved.get('handover', '')   # for the next message
        self.renewing = False                   # writing the handover now
        self.began = 0                          # when this turn did
        self.doing = None                       # {tool, text} right now
        self.client = None
        self.reader = None
        self.state = 'idle'         # queued, working, waiting or checking
        self.pending = saved.get('pending', []) # messages of a queued job
        if self.pending:
            self.state = 'queued'
        self.waiting = {}                       # approval id -> its card
        self.touched = set()                    # files changed in this turn
        self.allowed = set()                    # actions allowed for good
        self.last = time.time()
        self.connecting = asyncio.Lock()
        self.checking = None                    # the task that checks the job
        self.helper = None                      # the reviewer, while it reads

    def rules(self):
        """What the agent is told besides its own file."""
        place = IN_A_COPY.format(root=self.root) if self.job else \
            IN_THE_FOLDER.format(only=', '.join(self.only))
        about = self.about
        return HOUSE_RULES.format(
            module=about.get('module') or '-', place=place,
            skill='`, and when you need them `'.join(
                [about['skill'], *about['more']]))

    def view(self):
        return {'name': self.name, 'agent': self.about['name'],
                'state': self.state,
                'model': self.model, 'context': self.context,
                'tokens': self.tokens, 'began': self.began,
                'doing': (self.helper and self.helper.doing) or self.doing,
                'team': self.team.view(),
                'approvals': [{k: v for k, v in w.items() if k != 'future'}
                              for w in self.waiting.values()]}

    def set_state(self, state):
        if state in ('working', 'checking') and self.state != 'waiting' \
                and state != self.state:
            self.began = int(time.time())
        if state not in ('working', 'checking'):
            self.doing = None
        self.state = state
        self.office.changed()
        self.office.next()

    def say(self, kind, **what):
        self.office.write(self.name, kind, **what)

    # --- Conversation -------------------------------------------------------

    async def send(self, text, pictures=(), attach=None, quiet=False):
        """A message of the owner. pictures: names of kept pictures. What a
        module marked may bring one more."""
        if self.renewing:
            raise ValueError('The agent is writing its notes for the new '
                             'conversation. Send this in a moment.')
        pictures = list(pictures)
        if attach and attach.get('picture'):
            try:
                talk.picture_path(attach['picture'])
                pictures.append(attach['picture'])
            except ValueError:
                pass                            # a note of another machine
        if not quiet:
            self.say('you', text=text, pictures=pictures, attach=attach)
        if self.job:
            await self.stop_check()
            self.office.jobs.change(self.job, state='open', rounds=0,
                                    checks=[], problems='')
            if self.state == 'queued' or (self.state == 'idle'
                                          and self.office.full()):
                self.pending.append([text, pictures, attach])
                self.office.save()
                return self.set_state('queued')
        await self.deliver(text, pictures, attach)

    async def go(self):
        """The turn of a queued job has come."""
        ready, self.pending = self.pending, []
        self.began = int(time.time())
        self.set_state('working')
        self.office.save()
        for message in ready:
            await self.deliver(*message)

    async def deliver(self, text, pictures, attach):
        content = []
        if self.handover:
            content.append({'type': 'text', 'text':
                            '[Your notes from the conversation before this '
                            f'one]\n\n{self.handover}'})
            self.handover = ''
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
        if self.state in ('idle', 'queued', 'checking'):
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
                self.session, self.counted = None, 0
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
        if self.checking:                       # its work is done
            return await self.close()
        self.say('error', text=f'{error}' or type(error).__name__)
        self.renewing = False
        if self.job and self.job['state'] == 'checking':
            self.office.jobs.change(self.job, state='open')
        self.office.desktop.tell(f'{self.about["title"]}: something failed',
                                 f'{error}', self.name)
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
        await self.settle()

    async def settle(self):
        """The turn is over: saves the copy of the job."""
        if self.job and self.job['state'] in jobs.OPEN:
            try:
                await asyncio.to_thread(self.office.jobs.save, self.job,
                                        self.job['title'])
            except (ValueError, OSError) as e:
                self.say('error', text=f'The copy could not be saved. {e}')
        self.touched.clear()
        self.office.save()
        self.set_state('checking' if self.checking else 'idle')

    async def turned(self, message):
        """The agent ended its turn."""
        done = self.job and self.job['state'] == 'checking'
        if done:                                # it used finish
            self.checking = asyncio.create_task(self._check())
        elif not message.is_error:
            self.office.desktop.tell(f'{self.about["title"]} answered',
                                     message.result or '', self.name)
        await self.settle()

    # --- The end of a job ---------------------------------------------------

    async def _check(self):
        """Tests and review, see checks.py."""
        import checks                           # it needs this file
        await asyncio.sleep(0)                  # turned() goes first
        while self.state == 'working':
            await asyncio.sleep(.05)            # the copy is being saved
        try:
            await checks.check(self)
        except asyncio.CancelledError:
            raise
        except Exception as e:                  # the page must show any
            traceback.print_exc()
            self.ready(f'The checks could not be made: {e}')

    async def stop_check(self):
        task, self.checking = self.checking, None
        if task and task is not asyncio.current_task():
            task.cancel()
            await asyncio.wait([task], timeout=STOP_WAIT)
        if self.state == 'checking':
            self.set_state('idle')

    async def again(self, problems):
        """The checks found something: back to the agent, but not forever."""
        import checks
        rounds = self.job.get('rounds', 0) + 1
        if rounds > checks.ROUNDS:
            return self.ready(problems)
        self.checking = None
        self.office.jobs.change(self.job, state='open', rounds=rounds)
        await self.deliver(f'{problems}\n\nThen use finish again.', (), None)

    def ready(self, problems=''):
        """Now it is the owner's turn. problems: what the checks left."""
        self.checking = None
        self.office.jobs.change(self.job, state='ready', problems=problems)
        self.say('ready', text='Ready to accept'
                 + (', with open problems.' if problems else '.'))
        self.set_state('idle')
        self.office.desktop.tell(
            f'Ready to accept: {self.job["title"]}',
            'With open problems.' if problems else self.job['report'],
            self.name)

    async def stop(self):
        """Stops the work, not the conversation."""
        if self.state == 'idle':
            return
        if self.job and self.job['state'] == 'checking':
            over = self.state == 'checking'     # the agent's turn is
            await self.stop_check()
            self.ready('You stopped the checks.')
            if over:
                return
        self.renewing = False
        if self.state == 'queued':
            self.pending = []
            self.office.save()
            return self.set_state('idle')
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
        self._forget()
        self.say('info', text='New conversation. The agent remembers only '
                              'what is in the project.')

    def _forget(self, handover=''):
        self.session, self.context, self.handover = None, 0, handover
        self.counted, self.team.mail, self.team.known = 0, [], {}
        self.allowed.clear()
        self.office.save()
        self.office.changed()

    async def renew(self):
        """A new conversation that starts from the agent's own summary."""
        if self.state != 'idle' or not self.session:
            raise ValueError('The agent is still working, or there is nothing '
                             'to continue.')
        self.renewing = True
        self.say('info', text='The agent writes down where it is.')
        await self.deliver(HAND_OVER, (), None)

    async def _renewed(self, summary):
        await self.close()
        self._forget(summary)
        self.say('handover', text=summary)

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
        if kind == 'StreamEvent' and not nested and not self.renewing:
            delta = message.event.get('delta') or {}
            if delta.get('type') == 'text_delta':
                self.office.tell({'type': 'typing', 'agent': self.name,
                                  'text': delta['text']})
        elif nested:
            pass                                # gate() writes it down
        elif kind == 'AssistantMessage':
            for block in message.content:
                name = type(block).__name__
                if name == 'TextBlock' and block.text.strip():
                    if self.renewing:
                        continue                # comes as the handover
                    self.say('agent', text=block.text)
                elif name == 'ToolUseBlock' and 'mcp__studio__' \
                        not in block.name and block.name != 'AskUserQuestion':
                    self.act(block.name, block.input, id=block.id)
            usage = getattr(message, 'usage', None)
            if usage:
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
            used = self.used_by(message)
            self.tokens += used
            self.team.rest()
            self.office.count(self.about['name'], used)
            renewing, self.renewing = self.renewing, False
            if renewing and message.result and not message.is_error:
                asyncio.get_running_loop().create_task(
                    self._renewed(message.result))
                return
            self.say('turn', tokens=used,
                     seconds=max(0, int(time.time()) - self.began))
            asyncio.get_running_loop().create_task(self.turned(message))

    def act(self, tool, what, id='', who=''):
        """Writes down an action. who: the helper that does it."""
        text = action_text(tool, what, self.root)
        why = what.get('description') or ''
        by = self.team.title(who) if who else ''
        if what.get('subagent_type') in self.team.members:
            text, why = self.team.title(what['subagent_type']), ''
        else:                                   # the team has its own lines
            self.say('tool', id=id, tool=tool, text=text, why=why, who=by)
        self.doing = {'tool': tool, 'text': why or text, 'who': by}
        if who:
            self.team.doing[who] = self.doing
        self.office.changed()

    def used_by(self, message):
        """Tokens of a turn, with those of its helpers. Only the total of
        the conversation has them."""
        total = sum(spent(m) for m in (
            getattr(message, 'model_usage', None) or {}).values())
        before, self.counted = self.counted, total or self.counted
        if total and before is not None and before <= total:
            return total - before
        return spent(message.usage)

    def keep_session(self, session):
        if session and session != self.session:
            self.session = session
            self.office.save()
        if self.state == 'idle':
            self.set_state('working')

    # --- Permission ---------------------------------------------------------

    async def gate(self, data, tool_use_id, context):
        """Claude Code asks this before every action, also of a helper."""
        tool, what = data['tool_name'], data.get('tool_input') or {}
        who = data.get('agent_type') if data.get('agent_id') else ''
        if no := self.team.refuse(who, tool, what):
            return hook('PreToolUse', permissionDecision='deny',
                        permissionDecisionReason=no)
        if who and not tool.startswith(team.MARK):
            self.act(tool, what, who=who)
        verdict, why = self.decide(tool, what)
        if tool == 'AskUserQuestion':
            verdict, why = rules.ASK, ''        # answered in may()
        elif verdict == rules.ASK and fingerprint(tool, what) in self.allowed:
            verdict, why = rules.ALLOW, ''
        if tool == 'SendMessage' and self.team.continues(who, what):
            verdict, why = rules.ALLOW, ''
            self.team.note(who or self.about['name'], self.team.whom(what),
                           what.get('message', ''), 'asks')
        if verdict == rules.ASK and tool != 'AskUserQuestion' \
                and self.automatic and not rules.grave(tool, what, self.root):
            if tool not in rules.WRITE:
                return {}                       # Claude Code judges it
            verdict = 'deny'                    # it does not know our folders
        if verdict == rules.ALLOW and tool in rules.WRITE:
            self.touched.add(str(rules.inside(what[rules.WRITE[tool]],
                                              self.root)))
        out = hook('PreToolUse', permissionDecision=verdict,
                   permissionDecisionReason=why)
        if verdict == rules.ALLOW and (
                better := self.team.prepare(who, tool, what)):
            out['hookSpecificOutput']['updatedInput'] = better
            whom = what.get('subagent_type')
            if whom in self.team.members:
                self.team.note(who or self.about['name'], whom,
                               what.get('prompt', ''), 'asks')
        return out

    async def after(self, data, tool_use_id, context):
        """After every action: what the team said meanwhile."""
        who = data.get('agent_type') if data.get('agent_id') else ''
        new = self.team.take(who or self.about['name'])
        return hook('PostToolUse', additionalContext='\n'.join(new)) \
            if new else {}

    async def helper_starts(self, data, tool_use_id, context):
        text = self.team.started(data['agent_id'], data['agent_type'])
        return hook('SubagentStart', additionalContext=text) if text else {}

    async def helper_ends(self, data, tool_use_id, context):
        text = self.team.ended(
            data['agent_id'], data['agent_type'],
            data.get('last_assistant_message'), data['stop_hook_active'])
        return hook('SubagentStop', additionalContext=text) if text else {}

    def decide(self, tool, what):
        return rules.decide(tool, what, self.root, self.office.taken(self),
                            self.only, (places.LOCAL, kept(self.root)))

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
        verdict, why = self.decide(tool, what)
        if verdict == rules.ALLOW:              # Claude Code is stricter with
            return True, None                   # .claude/ than the owner is
        card = {'id': uuid.uuid4().hex, 'tool': tool,
                'text': action_text(tool, what, self.root, full=True),
                'why': why, 'grave': rules.grave(tool, what, self.root),
                'repeat': can_repeat(tool, what),
                'future': asyncio.get_running_loop().create_future()}
        self.waiting[card['id']] = card
        self.set_state('waiting')
        self.office.desktop.tell(f'{self.about["title"]} asks: allow this?',
                                 card['text'], self.name)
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
                where := rules.inside(what[rules.WRITE[tool]], self.root)):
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
            answer = await future
            self.say('asked', text=text, answer=answer)
            return answer
        except asyncio.CancelledError:
            return 'No answer: the owner stopped this. Do not go on.'
        finally:
            self.office.asking.pop(number, None)
            if self.client:                     # not if it was closed
                self.set_state('working')

    async def show(self, picture='', text='', show=None):
        name = talk.keep_picture(self.root / picture) if picture else ''
        self.say('show', picture=name, text=text, show=show,
                 module=self.about.get('module', ''))
        return 'The owner can see it.'

    async def finish(self, title, report, unchecked=''):
        """The agent says that the job is done."""
        if not self.job:
            raise ValueError('This conversation is not a job.')
        if left := self.office.jobs.conflicts(self.job):
            raise ValueError('Marks of a conflict are still in '
                             + ', '.join(left))
        self.office.jobs.change(
            self.job, state='checking', title=jobs.short_title(title),
            report=report, unchecked=unchecked, checks=[], problems='')
        self.office.changed()                   # the page shows it right away
        self.say('finish', title=title, text=report, unchecked=unchecked)
        return 'The studio checks it now. End your turn with one line.'

    async def propose(self, why, items):
        """A plan of jobs, for the owner to start."""
        # In a thread: who holds the lock may be waiting for this loop.
        await asyncio.to_thread(self.office.plans.add, self.name, why, items,
                                self.office.people)
        self.say('plan', text=why)
        self.office.changed()
        self.office.desktop.tell(f'{self.about["title"]} proposes a plan', why,
                                 'home')
        return ('The owner sees the plan, can change it and starts it. You '
                'hear from it when all of it is over. End your turn with one '
                'line.')


class Office:
    """All agents, and what everybody who watches the page is told."""

    def __init__(self, make_client):
        self._make = make_client
        self.loop = asyncio.new_event_loop()
        self.saved = self._load()
        self.asking = {}                        # question -> (agent, future)
        self.limit = None                       # a warning about usage limits
        self.desktop = notify.Desktop()
        self.used = places.read(places.LOCAL / 'usage.json', {})
        self.settings = settings.load()
        self.screen = sandbox.Screen()          # starts when it is needed
        self.watchers = set()
        self.guard = threading.Lock()
        self.jobs = jobs.Jobs()
        self.plans = plans.Plans()
        self.one_check = asyncio.Lock()         # tests of one job at a time
        self.people = {}                        # name -> its agent file
        self.members = {}                       # the same, of their teams
        self.talks = {}                         # name -> Conversation
        found = map(read_agent, sorted(places.AGENTS.rglob('*.md')))
        for about in sorted(found, key=lambda a: a['order']):
            if about['reports_to']:
                self.members[about['name']] = about
            elif not about['helper']:           # those only work for others
                self.people[about['name']] = about
        team.check(self.members, self.people)
        for name, about in self.people.items():
            if not about['copy']:
                self.talks[name] = Conversation(self, about)
        for job in self.jobs.open():
            if job['agent'] in self.people:
                self._open(job)
        threading.Thread(target=self._run, daemon=True).start()

    def _run(self):
        asyncio.set_event_loop(self.loop)
        self.loop.create_task(self._close_idle())
        self.loop.call_soon(self.next)
        for c in self.talks.values():           # checks go on after a restart
            if c.job and c.job['state'] == 'checking':
                c.state = 'checking'
                c.checking = self.loop.create_task(c._check())
        self.loop.run_forever()

    def do(self, coroutine, wait=None):
        """Runs a coroutine of an agent from another thread."""
        future = asyncio.run_coroutine_threadsafe(coroutine, self.loop)
        return future.result(wait) if wait else future

    def call(self, function, *args):
        async def run():
            return function(*args)
        return self.do(run(), wait=STOP_WAIT)

    async def set(self, name, value):
        """A setting of the owner, for everybody at once."""
        self.settings = settings.change(name, value)
        for c in list(self.talks.values()):
            if c.client:
                await c.client.set_permission_mode(mode(c))
            if c.automatic:                     # what waits goes on
                for card in list(c.waiting.values()):
                    if not card['grave'] and not card['future'].done():
                        c.decided(card, True, False, 'automatic from now on')
        self.changed()

    def talk(self, name):
        if name in self.talks:
            return self.talks[name]
        if name in self.jobs.all:
            raise ValueError('This job is over. Start a new one.')
        if name in self.people:
            raise ValueError(f'{self.people[name]["title"]} works in jobs. '
                             'Send a message to start one.')
        raise ValueError(f'There is no agent "{name}". Agents: '
                         f'{", ".join(self.people)}.')

    def person(self, name):
        """The agent of a conversation, also of one that is over."""
        job = self.jobs.all.get(name)
        name = job['agent'] if job else name
        if name not in self.people:
            raise ValueError(f'There is no agent "{name}".')
        return name

    def title(self, name):
        try:
            return self.people[self.person(name)]['title']
        except ValueError:
            return name.capitalize()            # an agent in a terminal

    def make_client(self, conversation):
        return self._make(conversation)

    # --- Jobs ---------------------------------------------------------------

    def _open(self, job):
        c = self.talks[job['id']] = Conversation(
            self, self.people[job['agent']], job)
        return c

    def send(self, name, text, pictures=(), attach=None, title=''):
        """A message to a conversation, or to an agent that starts a job with
        it. Returns the name of the conversation."""
        if name in self.people and self.people[name]['copy']:
            title = title or (text if text.strip()
                              else (attach or {}).get('text', ''))
            job = self.jobs.create(name, title)
            c = self.call(self._open, job)
            name = job['id']
            if missing := self.jobs.not_in_a_copy():
                more = f' and {len(missing) - 5} more' if missing[5:] else ''
                c.say('info', text='Not in this copy, because it is not '
                      f'committed: {", ".join(missing[:5])}{more}.')
        elif name in self.jobs.all and name not in self.talks:
            return self.send(self.person(name), text, pictures, attach, title)
        self._tell(self.talk(name), text, pictures, attach)
        return name

    def _tell(self, conversation, *message):
        self.do(conversation.send(*message))
        self.call(lambda: None)                 # it is at work by now

    def full(self):
        return sum(1 for c in self.talks.values()
                   if c.job and c.state in ('working', 'checking')) >= JOBS_AT_ONCE

    def next(self):
        """Starts a queued job if there is room."""
        for c in self.talks.values():
            if c.state == 'queued' and not self.full():
                c.state = 'working'             # its place is taken now
                self.loop.create_task(c.go())

    # --- Plans --------------------------------------------------------------

    def plan(self, number, do, items=(), n=0):
        """What the owner does with a plan: start or refuse it; go: start its
        job n now; skip: leave job n out."""
        if do == 'start':
            self.plans.start(number, items, self.people)
        elif do == 'refuse':
            self.plans.refuse(number)
        elif do == 'go':
            self._begin(self.plans.find(number), n)
        elif do == 'skip':
            self.plans.change(number, n, state='removed')
        else:
            raise ValueError(f'A plan cannot "{do}".')
        self.advance()

    def _begin(self, plan, n):
        item = plan['items'][n - 1]
        if item['state'] != 'waiting':
            raise ValueError('This job was started or removed.')
        name = self.send(item['agent'], self.plans.brief(
            plan, n, self.jobs.all), title=item['title'])
        self.plans.change(plan['id'], n, state='started', job=name)
        self.jobs.change(self.jobs.all[name], task=item['task'])

    def advance(self):
        """Starts what a plan was waiting for, and ends plans."""
        with self.plans.lock:
            for plan in [p for p in self.plans.all
                         if p['state'] == 'started']:
                for n, _ in self.plans.due(plan, self.jobs.all):
                    self._begin(plan, n)
                if self.plans.finished(plan, self.jobs.all):
                    plan['state'] = 'over'
                    self.plans.write()
                    by = self.talks.get(plan['by'])
                    if by and not by.job:
                        self._tell(by, self.plans.summary(plan,
                                                          self.jobs.all))
        self.changed()

    def accept(self, name, title):
        c = self.talk(name)
        if not c.job:
            raise ValueError('This is not a job.')
        if c.state != 'idle':
            raise ValueError('The agent is still working. Stop it, or wait.')
        if os.environ.get('STUDIO_STAND_IN'):
            raise ValueError('With the stand-in nothing is accepted.')
        try:
            commit = self.jobs.accept(c.job, title)
        except jobs.Conflict as e:
            self._tell(c, (
                'I want to accept your work, but the project changed in the '
                f'same places: {", ".join(e.files)}. The changes of the '
                'project are now in your copy, with conflict marks (<<<<<<<) '
                'where both differ. Keep what both sides wanted. For pictures '
                'and other files without marks, make them again from their '
                'source. Then run the tests and use finish again.'))
            return {'conflict': e.files}
        self._over(c)
        self.advance()
        return {'commit': commit}

    def drop(self, name):
        c = self.talk(name)
        if not c.job:
            raise ValueError('This is not a job.')
        self.do(c.stop_check(), wait=30)
        self.do(c.close(), wait=30)
        self.jobs.drop(c.job)
        self._over(c)
        self.advance()

    def _over(self, c):
        self.do(c.close(), wait=30)
        self.call(self.talks.pop, c.name, None)
        talk.withdraw(c.name)
        self.call(self.save)
        self.call(self.changed)
        self.talk_changed()

    async def _close_idle(self):
        while True:
            await asyncio.sleep(60)
            for a in list(self.talks.values()):
                if (a.client and a.state == 'idle'
                        and time.time() - a.last > IDLE_CLOSE):
                    await a.close()

    def close(self):
        async def all_of_them():
            for a in list(self.talks.values()):
                await a.stop_check()
                if a.client:
                    await a.close()
        self.do(all_of_them(), wait=30)
        self.screen.stop()

    def taken(self, me):
        """{file: agent} of what the others are changing in this folder."""
        return {f: a.about['title'] for a in list(self.talks.values())
                if a is not me and a.root == me.root for f in a.touched}

    def answered(self, question):
        """An answer arrived: to the agent that waits for it, or, if its
        conversation was closed meanwhile, as a message."""
        text = talk.answer_text(question)
        agent, future = self.asking.get(question['id'], (None, None))
        if future and not future.done():
            future.set_result(text)
        elif question['agent'] in self.talks:
            self.loop.create_task(self.talks[question['agent']].send(
                f'My answer to your question "{question["text"]}": {text}'))
        else:
            return                              # `studio.py wait` tells it
        talk_read(question['id'])

    def count(self, agent, tokens):
        """Adds to what an agent used today."""
        today = self.used.setdefault(time.strftime('%F'), {})
        today[agent] = today.get(agent, 0) + tokens
        places.write(places.LOCAL / 'usage.json', self.used)

    def limits(self, info):
        if info.status != 'allowed' and not self.limit:
            self.desktop.tell('Claude usage limit',
                              info.status.replace('_', ' '))
        self.limit = None if info.status == 'allowed' else {
            'status': info.status, 'resets_at': info.resets_at}
        self.changed()

    # --- Memory of this computer --------------------------------------------

    def _load(self):
        path = places.LOCAL / 'agents.json'
        return json.loads(path.read_text()) if path.exists() else {}

    def save(self):
        # Conversations from before there were jobs stay in the file.
        self.saved.update({a.name: {
            'session': a.session, 'model': a.model, 'context': a.context,
            'pending': a.pending, 'tokens': a.tokens,
            'counted': a.counted, 'mail': a.team.mail,
            'known': a.team.known,
            'handover': a.handover} for a in list(self.talks.values())})
        places.write(places.LOCAL / 'agents.json', self.saved)

    def write(self, agent, kind, **what):
        """One line of a conversation, in its file and on the page."""
        line = {'kind': kind, 'time': int(time.time()), **what}
        path = places.LOCAL / f'{agent}.jsonl'
        path.parent.mkdir(parents=True, exist_ok=True)
        with open(path, 'a') as f:
            f.write(json.dumps(line, ensure_ascii=False) + '\n')
        self.tell({'type': 'line', 'agent': agent, 'line': line})

    def history(self, agent, last=1500):
        self.person(agent)                      # it exists
        path = places.LOCAL / f'{agent}.jsonl'
        if not path.exists():
            return []
        return [json.loads(x) for x in path.read_text().splitlines()[-last:]]

    # --- Who watches --------------------------------------------------------

    def tell(self, event):
        with self.guard:
            for queue in self.watchers:
                queue.put(event)

    def changed(self):
        self.tell({'type': 'agents', **self.view()})

    def talk_changed(self):
        self.tell({'type': 'talk', 'talk': talk.load()})

    def view(self):
        """Who there is, what they do, and the jobs, the last ones first."""
        everything = sorted(self.jobs.all.values(),
                            key=lambda j: j['created'], reverse=True)
        over = [j for j in everything if j['state'] not in jobs.OPEN]
        hide = ('prompt', 'skill', 'more')
        return {
            'agents': [{k: v for k, v in p.items() if k not in hide}
                       | {'module': p.get('module', ''),
                          'team': [{k: m[k] for k in (
                              'name', 'title', 'description', 'reports_to',
                              'model')} for m in team.below(
                                  p['name'], self.members).values()]}
                       for p in self.people.values()],
            'talks': [c.view() for c in list(self.talks.values())],
            'jobs': [j for j in everything if j not in over] + over[:SHOWN],
            'plans': [p for p in self.plans.all
                      if p['state'] in ('proposed', 'started')],
            'today': self.used.get(time.strftime('%F'), {}),
            'settings': self.settings,
            'limit': self.limit}


def talk_read(number):
    with talk.changing() as t:
        talk.find(t['questions'], number)['read'] = True


# These ask every time, also after "don't ask again".
EVERY_TIME = re.compile(r'\b(rm|rmdir|unlink|shred|delete|push|install|reset|'
                        r'clean|restore|checkout|sudo|pkill|kill|dd|mv)\b')


def kept(root):
    """Where Claude Code keeps long results of a conversation in root, for the
    agent to read again."""
    return Path.home() / '.claude/projects' / re.sub(
        r'[^A-Za-z0-9]', '-', os.path.realpath(root))


def can_repeat(tool, what):
    return tool == 'Bash' and not EVERY_TIME.search(what.get('command', ''))


def fingerprint(tool, what):
    return tool, json.dumps({k: v for k, v in what.items()
                             if k != 'description'}, sort_keys=True)


def action_text(tool, what, root, full=False):
    """An action in one line, or all of it for an approval."""
    if tool == 'Bash':
        text = what.get('command', '')
    elif tool in rules.WRITE or tool in rules.READ:
        text = what.get('file_path') or what.get('notebook_path') or ''
        try:
            text = str(Path(text).relative_to(root))
        except ValueError:
            pass
        if full:
            for key in ('old_string', 'new_string', 'content'):
                if what.get(key):
                    text += f'\n\n{key.replace("_string", "")}:\n{what[key]}'
    else:
        text = json.dumps(what, ensure_ascii=False)
    return text[:CUT] if full else text.splitlines()[0][:200] if text else ''


def spent(usage):
    """Tokens that count: new ones and the answer. What is read again from the
    cache in every step costs a tenth and is left out. Claude Code writes them
    in one way for a turn and in another for a model."""
    return sum((usage or {}).get(k) or 0 for k in (
        'input_tokens', 'cache_creation_input_tokens', 'output_tokens',
        'inputTokens', 'cacheCreationInputTokens', 'outputTokens'))


def hook(event, **out):
    return {'hookSpecificOutput': {'hookEventName': event, **out}}


def result_text(content):
    if isinstance(content, list):
        content = '\n'.join(c.get('text', f'({c.get("type")})')
                            for c in content)
    return (content or '')[:CUT]


# --- The real thing ---------------------------------------------------------

def mode(agent):
    """How Claude Code treats what the hook leaves open."""
    return 'auto' if agent.automatic else 'default'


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
        options = [dict(o, picture=str(agent.root / o['picture']))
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

    @sdk.tool('finish', 'Say that this job is done and checked. The owner '
              'sees your report and what changed, and accepts it.', {
                  'type': 'object', 'required': ['title', 'report'],
                  'properties': {
                      'title': {'type': 'string', 'description': 'What '
                                'changed, in one line: it becomes the commit '
                                'message.'},
                      'report': {'type': 'string', 'description': 'For the '
                                 'owner: the result first, then how you '
                                 'checked it. Short.'},
                      'unchecked': {'type': 'string', 'description': 'What '
                                    'nobody has checked yet, if anything.'}}})
    async def finish(a):
        return await careful(agent.finish(a['title'], a['report'],
                                          a.get('unchecked', '')))

    who = '; '.join(f'{n}: {p["description"]}'
                    for n, p in agent.office.people.items() if p['copy'])

    @sdk.tool('propose_work', 'Propose jobs to the owner: who does what, in '
              'which order. The owner can change the plan and starts it. A '
              'new proposal replaces the one that waits. Agents that work in '
              f'jobs: {who}', {
                  'type': 'object', 'required': ['why', 'jobs'],
                  'properties': {
                      'why': {'type': 'string', 'description': 'What the '
                              'player gets from all of it, in one or two '
                              'sentences.'},
                      'jobs': {'type': 'array', 'items': {
                          'type': 'object',
                          'required': ['title', 'agent', 'goal', 'done'],
                          'properties': {
                              'title': {'type': 'string'},
                              'agent': {'type': 'string'},
                              'goal': {'type': 'string', 'description':
                                       'All that the agent must know: it sees '
                                       'the project, not this conversation.'},
                              'done': {'type': 'string', 'description': 'How '
                                       'anybody can tell that it is done.'},
                              'after': {'type': 'array',
                                        'items': {'type': 'integer'},
                                        'description': 'Numbers, from 1, of '
                                        'jobs in this list that must be '
                                        'accepted before.'},
                              'task': {'type': 'string', 'description':
                                       'Its number in TODO.md.'}}}}}})
    async def propose_work(a):
        return await careful(agent.propose(a['why'], a['jobs']))

    @sdk.tool('verdict', 'The result of your review.', {
        'type': 'object', 'required': ['summary', 'problems'],
        'properties': {
            'summary': {'type': 'string', 'description': 'One or two '
                        'sentences for the owner.'},
            'problems': {'type': 'array', 'items': {
                'type': 'object', 'required': ['text', 'must'],
                'properties': {
                    'file': {'type': 'string'}, 'line': {'type': 'integer'},
                    'text': {'type': 'string', 'description': 'What goes '
                             'wrong, when, and what to do.'},
                    'must': {'type': 'boolean', 'description': 'true: it '
                             'must be fixed before the owner sees it.'}}}}}})
    async def verdict(a):
        return await careful(agent.verdict(a['summary'], a['problems']))

    @sdk.tool('team_say', 'Send a message to an agent of your team, without '
              'waiting for an answer.', {
                  'type': 'object', 'required': ['to', 'text'],
                  'properties': {'to': {'type': 'string'},
                                 'text': {'type': 'string'}}})
    async def team_say(a):
        return await careful(agent.team.say(a['me'], a['to'], a['text']))

    @sdk.tool('team_listen', 'Wait for a message of your team, two minutes at '
              'most.', {'type': 'object', 'properties': {}})
    async def team_listen(a):
        return await careful(agent.team.listen(a['me']))

    about = agent.about
    tools = [t for t in (ask_owner, show_owner, propose_work, finish, verdict)
             if t.name in agent.offers and (agent.job or t is not finish)]
    if agent.team.members:
        tools += [team_say, team_listen]

    def hooks(function):
        return [sdk.HookMatcher(hooks=[function], timeout=NEVER)]
    return sdk.ClaudeSDKClient(sdk.ClaudeAgentOptions(
        cwd=agent.root, cli_path=shutil.which('claude'), model=agent.model,
        resume=agent.session, setting_sources=['user', 'project'],
        system_prompt={
            'type': 'preset', 'preset': 'claude_code',
            'append': about['prompt'] + '\n' + agent.rules()},
        hooks={'PreToolUse': hooks(agent.gate),
               'PostToolUse': hooks(agent.after),
               'SubagentStart': hooks(agent.helper_starts),
               'SubagentStop': hooks(agent.helper_ends)},
        permission_mode=mode(agent), can_use_tool=may,
        include_partial_messages=True,
        mcp_servers={'studio': sdk.create_sdk_mcp_server(
            'studio', tools=tools)},
        sandbox=sandbox.settings(agent.root, agent.only),
        strict_mcp_config=True, max_buffer_size=MESSAGE_LIMIT,
        env={'MCP_TOOL_TIMEOUT': str(NEVER * 1000),
             'STUDIO_AGENT': agent.name, 'STUDIO_HOME': str(places.HOME),
             'STUDIO_DISPLAY': agent.office.screen.start()}))
