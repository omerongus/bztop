"""What happens to a job between "I am done" and the owner: the tests of what
it changed, and a review by an agent that did not write it.

Problems go back to the agent of the job, ROUNDS times at most. After that the
owner sees the job with the problems that are left.
"""
import asyncio
import os
import re
import signal
from pathlib import Path

import agents
import game
import jobs
import places
import sandbox

ROUNDS = 2
LIMIT = 20 * 60                                 # seconds for one test run
TAIL = 3000                                     # characters of a failed run
REVIEWER = 'reviewer'
GAME = re.compile(r'\.(gd|tscn|tres|gdshader|gdshaderinc|cfg|csv)$|'
                  r'^project\.godot$|^assets/|^tests/|^tools/')
SKILL = re.compile(r'^\.claude/skills/([\w-]+)/(?:scripts|module|tests)/')
PACKAGES = ('pytest', 'pytest-xdist', 'numpy', 'scipy', 'pillow',
            'shapely>=2.1')
WITH = [x for p in PACKAGES for x in ('--with', p)]
RULES = """
You work inside BZTOP Studio. Nobody reads your messages and nobody answers:
only your verdict counts. Load your skill `{skill}` first.

- You are in the job's copy of the project, {root}. You cannot change it; notes
  and trials go to build/ or $TMPDIR.
- End with the tool verdict, once.
"""
BRIEF = """Review job {id} before the owner sees it.

What the owner asked for:
{asked}

What the agent says it did:
{report}
Not checked, it says: {unchecked}

Changed: {files}
See it with `git diff {base}`. Tests the studio ran: {tests}.
{before}"""


def commands(folder, files):
    """[(title, command)]: the tests of what changed."""
    found = []
    if any(GAME.search(f) and not f.startswith('.claude/') for f in files) \
            and (folder / 'tools/run_tests.sh').exists():
        found.append(('Tests of the game', ['tools/run_tests.sh']))
    for skill in sorted({m[1] for f in files if (m := SKILL.match(f))}):
        tests = f'.claude/skills/{skill}/tests'
        if (folder / tests).is_dir():
            found.append((f'Tests of the skill {skill}', [
                'uv', 'run', '-q', '--no-project', '--offline', *WITH,
                'python', '-m', 'pytest', '-q', '-n', '4', tests]))
    return found


def walled(folder, command):
    """The command in a sandbox like the one of the agents: what it runs was
    written by one. It has no network, and writes only in the copy."""
    home, run = Path.home(), f'/run/user/{os.getuid()}'
    readable = [places.ROOT, *(home / p for p in sandbox.READABLE)]
    writable = [folder, game.cache(folder), home / '.cache/uv']
    game.cache(folder).mkdir(parents=True, exist_ok=True)

    def bind(how, paths):
        return [x for p in paths for x in (how, str(p), str(p))]
    return ['bwrap', '--die-with-parent', '--unshare-pid', '--unshare-net',
            '--ro-bind', '/', '/', '--dev', '/dev', '--proc', '/proc',
            '--tmpfs', '/tmp', '--tmpfs', str(home), '--tmpfs', run,
            *bind('--ro-bind-try', readable), *bind('--bind-try', writable),
            *bind('--ro-bind-try', [sandbox.git_folder()]),
            '--chdir', str(folder), '--unsetenv', 'STUDIO_DISPLAY',
            '--setenv', 'TMPDIR', '/tmp', *command]


async def run(folder, command, limit=LIMIT):
    """(good, output). Whoever cancels this ends the command."""
    process = await asyncio.create_subprocess_exec(
        *walled(folder, command), start_new_session=True,
        stdin=asyncio.subprocess.DEVNULL, stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.STDOUT)
    try:
        out, _ = await asyncio.wait_for(process.communicate(), limit)
    except TimeoutError:
        return False, f'It did not end in {limit // 60} minutes.'
    finally:
        if process.returncode is None:
            os.killpg(process.pid, signal.SIGKILL)
            await process.wait()
    return process.returncode == 0, out.decode(errors='replace').strip()


async def fetch_packages():
    """The wall has no network: gets what the tests need before."""
    process = await asyncio.create_subprocess_exec(
        'uv', 'run', '-q', '--no-project', *WITH, 'python', '-c', '',
        stdin=asyncio.subprocess.DEVNULL, stdout=asyncio.subprocess.DEVNULL,
        stderr=asyncio.subprocess.DEVNULL)
    await process.wait()


async def check(c):
    """Checks the job of the conversation c, and makes it ready or gives it
    back to its agent."""
    office, job = c.office, c.job
    changes = await asyncio.to_thread(office.jobs.changes, job)
    files = [f['name'] for f in changes['files']]
    done = []

    def note(title, good, text=''):
        done.append({'title': title, 'good': good, 'text': text})
        c.say('check', title=title, good=good, text=text)
        office.jobs.change(job, checks=done)
    todo = commands(c.root, files)
    async with office.one_check:                # they need memory
        if any(command[0] == 'uv' for _, command in todo):
            await fetch_packages()
        for title, command in todo:
            c.doing = {'tool': 'Check', 'text': title}
            office.changed()
            good, text = await run(c.root, command)
            note(title, good, text[-300:] if good else text[-TAIL:])
            if not good:
                return await c.again(f'{title}: they fail.\n\n'
                                     f'{text[-TAIL:]}')
    if REVIEWER in office.people and any(
            not f.startswith(jobs.NOTEBOOK) for f in files):
        verdict = await Review(c, files, done).review()
        problems = [p for p in verdict['problems'] if p.get('must')]
        text = '\n'.join([verdict['summary'], *map(_line,
                                                   verdict['problems'])])
        note('Review', None if verdict.get('lost') else not problems, text)
        if problems:
            return await c.again('The reviewer found this. Fix what is '
                                 'right; if something is wrong, say why in '
                                 f'your next report.\n\n{text}')
    c.ready()


def _line(p):
    where = f'{p["file"]}:{p["line"]}' if p.get('line') else p.get('file', '')
    kind = '**Must be fixed.** ' if p.get('must') else 'Suggestion. '
    return f'- {kind}{f"`{where}` " if where else ""}{p["text"]}'


class Review(agents.Conversation):
    """The reviewer reads one job in a conversation of its own, and nobody has
    to answer it. What it does is written to .studio/JOB-review.jsonl."""
    offers = ('verdict',)
    automatic = False                           # it only reads

    def __init__(self, c, files, tests):
        super().__init__(c.office, c.office.people[REVIEWER], c.job,
                         f'{c.job["id"]}-review')
        self.only, self.session = ('build',), None
        self.of, self.files, self.tests = c, files, tests
        self.found = None                       # what verdict() was told
        self.result = asyncio.get_running_loop().create_future()

    def rules(self):
        return RULES.format(skill=self.about['skill'], root=self.root)

    def brief(self):
        job, office = self.job, self.office
        asked = [x['text'] for x in office.history(job['id'])
                 if x['kind'] == 'you' and x['text']]
        before = [x['text'] for x in office.history(job['id'])
                  if x['kind'] == 'check' and x['title'] == 'Review']
        return BRIEF.format(
            id=job['id'], asked='\n\n'.join(asked)[-6000:],
            report=job['report'], unchecked=job.get('unchecked') or 'nothing',
            files=', '.join(self.files[:40]), base=office.jobs.base(job),
            tests=', '.join(t['title'] for t in self.tests
                            if t['title'] != 'Review') or 'none',
            before='You reviewed it before and found the following. Look '
                   'mainly at whether it is solved; do not raise new small '
                   f'things.\n\n{before[-1]}' if before else '')

    async def review(self):
        """{summary, problems: [{file, line, text, must}]}"""
        self.of.helper = self
        try:
            await self.deliver(self.brief(), (), None)
            return await self.result
        finally:
            self.of.helper = None
            await self.close()

    async def verdict(self, summary, problems):
        self.found = {'summary': summary, 'problems': problems}
        return 'Thank you. End here.'

    def _lost(self, why):
        if not self.result.done():
            self.result.set_result(self.found or {'summary': why, 'problems': [],
                                    'lost': True})

    async def turned(self, message):
        self._lost('The reviewer gave no verdict. '
                   + (message.result or message.subtype)[:1000])

    async def broken(self, error):
        self._lost(f'The review could not be done: {error}')

    async def settle(self):
        self.state = 'idle'

    def set_state(self, state):
        self.state = state
        self.office.changed()

    async def may(self, tool, what, context):
        return False, 'Nobody can allow this in a review. Go on without it.'
