"""An agent that is not Claude: for the tests and for trying the page. It uses
no tokens. It does what the message says:

  "run COMMAND"   an action, through the rules and maybe your approval
  "write PATH"    an edit, the same way
  "ask"           a question with two options
  "make PATH"     writes a file in the copy of the job, really
  "finish"        says that the job is done
  "plan"          proposes two jobs, the second after the first
  "team"          starts its leads, and each lead its group; they talk
  "slow"          works until it is stopped
  "crash"         its process ends
Anything else is repeated back.
"""
import asyncio
import uuid
from dataclasses import dataclass, field


@dataclass
class TextBlock:
    text: str


@dataclass
class ToolUseBlock:
    id: str
    name: str
    input: dict


@dataclass
class ToolResultBlock:
    tool_use_id: str
    content: str
    is_error: bool = False


@dataclass
class AssistantMessage:
    content: list
    usage: dict = field(default_factory=lambda: {'input_tokens': 1200})


@dataclass
class UserMessage:
    content: list


@dataclass
class StreamEvent:
    event: dict


@dataclass
class ResultMessage:
    session_id: str
    subtype: str = 'success'
    is_error: bool = False
    result: str = ''
    usage: dict = field(default_factory=lambda: {
        'input_tokens': 200, 'output_tokens': 100,
        'cache_read_input_tokens': 9000})


class StandIn:
    """Behaves like ClaudeSDKClient for what agents.py uses of it."""

    def __init__(self, agent):
        self.agent = agent
        self.session = agent.session or str(uuid.uuid4())
        self.queue = None
        self.work = None

    async def connect(self):
        self.queue = asyncio.Queue()

    async def disconnect(self):
        if self.work:
            self.work.cancel()

    async def set_model(self, model):
        pass

    async def set_permission_mode(self, mode):
        self.mode = mode

    async def interrupt(self):
        if self.work:
            self.work.cancel()
        self.queue.put_nowait(ResultMessage(self.session,
                                            'error_during_execution', True))

    async def query(self, messages):
        async for m in messages:
            content = m['message']['content']
            words = ' '.join(c.get('text', '(picture)') for c in content)
            self.work = asyncio.create_task(self.answer(words))

    async def receive_messages(self):
        while (m := await self.queue.get()) is not None:
            yield m

    async def act(self, tool, what):
        """One action, as Claude Code does it: hook, permission, result."""
        number = uuid.uuid4().hex
        self.queue.put_nowait(AssistantMessage([ToolUseBlock(number, tool,
                                                             what)]))
        out = await self.agent.gate({'tool_name': tool, 'tool_input': what},
                                    number, None)
        # Left open in automatic mode: Claude Code would judge, here all is well.
        verdict = out['hookSpecificOutput']['permissionDecision'] \
            if out else 'allow'
        good, extra = True, None
        if verdict == 'deny':
            good, extra = False, out['hookSpecificOutput'][
                'permissionDecisionReason']
        elif verdict != 'allow':
            good, extra = await self.agent.may(tool, what, None)
        self.queue.put_nowait(UserMessage([ToolResultBlock(
            number, 'done (not really)' if good else extra, not good)]))
        return good

    async def helper(self, boss, name, prompt):
        """A helper from its start to its report, with the helpers it leads."""
        agent, number = self.agent, uuid.uuid4().hex

        def by(who, tool, what):
            return {'tool_name': tool, 'tool_input': what,
                    **({'agent_id': number, 'agent_type': who} if who else {})}
        await agent.gate(by(boss, 'Agent', {'subagent_type': name,
                                            'prompt': prompt}), '', None)
        await agent.helper_starts(by(name, '', {}), '', None)
        await asyncio.sleep(.3)
        await agent.gate(by(name, 'Read', {'file_path': f'{name}.md'}), '',
                         None)
        members = agent.team.members
        mates = [n for n in members if n != name
                 and members[n]['reports_to'] == members[name]['reports_to']]
        if mates:
            await agent.team.say(name, mates[0], f'{name} is ready.')
        await asyncio.gather(*(
            self.helper(name, n, f'Help {name}.') for n in members
            if members[n]['reports_to'] == name))
        await asyncio.sleep(.3)
        end = {**by(name, '', {}), 'last_assistant_message': f'{name} did it.'}
        if await agent.helper_ends({**end, 'stop_hook_active': False}, '',
                                   None):       # it had mail
            await agent.helper_ends({**end, 'stop_hook_active': True}, '',
                                    None)

    async def review(self):
        """Files called "bad" must be fixed."""
        bad = [f for f in self.agent.files if 'bad' in f
               and 'good' not in (self.agent.root / f).read_text()]
        await self.agent.verdict('Looked at it.', [
            {'file': f, 'text': 'This is bad.', 'must': True} for f in bad])
        self.queue.put_nowait(ResultMessage(self.session, result='Done.'))

    async def answer(self, words):
        if 'verdict' in self.agent.offers:
            return await self.review()
        order = words.split(']\n\n')[-1].strip()
        verb, _, rest = order.partition(' ')
        text = f'You said: **{order}**'
        if verb == 'run':
            good = await self.act('Bash', {'command': rest})
            text = 'It ran.' if good else 'You refused it.'
        elif verb == 'write':
            good = await self.act('Write', {'file_path': rest, 'content': 'x'})
            text = 'Written.' if good else 'You refused it.'
        elif verb == 'make':
            path = self.agent.root / rest
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(self.agent.name + '\n')
            text = 'Made.'
        elif verb == 'finish':
            try:
                text = await self.agent.finish('A finished job', 'It works.')
            except ValueError as e:
                text = f'{e}'
        elif verb == 'plan':
            who = next(n for n, p in self.agent.office.people.items()
                       if p['copy'])
            text = await self.agent.propose('Two files.', [
                {'title': 'First file', 'agent': who, 'goal': 'make 1.txt'},
                {'title': 'Second file', 'agent': who, 'goal': 'make 2.txt',
                 'after': [1]}])
        elif verb == 'team':
            members = self.agent.team.members
            await asyncio.gather(*(
                self.helper('', n, order) for n in members
                if members[n]['reports_to'] == self.agent.team.top))
            text = f'{len(members)} worked.'
        elif verb == 'ask':
            text = 'You chose: ' + await self.agent.ask(
                'Which colour?', [{'title': 'Red', 'detail': 'Warm'},
                                  {'title': 'Green'}])
        elif verb == 'slow':
            await asyncio.sleep(3600)
        elif verb == 'crash':
            self.queue.put_nowait(None)
            return
        for piece in text.split(' '):
            self.queue.put_nowait(StreamEvent({'delta': {
                'type': 'text_delta', 'text': piece + ' '}}))
            await asyncio.sleep(.02)
        self.queue.put_nowait(AssistantMessage([TextBlock(text)]))
        self.queue.put_nowait(ResultMessage(self.session, result=text))
