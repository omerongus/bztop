"""What an agent may do without asking the owner.

Free: reading the project, editing its files, and running commands, because
they run in a sandbox (sandbox.py) that lets them write only in the project.
What asks is what the sandbox cannot judge: deleting, everything that changes
git or leaves this computer, installing, and stopping programs.

The sandbox is the wall. The list below is about commands that say plainly what
they do; a script can delete files of the project without asking.

In automatic mode (settings.py) Claude Code judges what would ask, except for
grave(): that always waits for the owner.
"""
import os
import re
from pathlib import Path

ALLOW, ASK = 'allow', 'ask'

# Tools of Claude Code that change nothing.
# What a helper agent does goes through these rules as well.
HARMLESS = {'Agent', 'Task', 'Glob', 'Grep', 'LS', 'ToolSearch', 'Skill', 'TodoWrite',
            'ListAgents', 'TaskStop', 'TaskCreate', 'TaskUpdate', 'TaskList', 'TaskGet', 'TaskOutput',
            'BashOutput', 'WebSearch', 'ListMcpResourcesTool'}
READ = {'Read': 'file_path', 'NotebookRead': 'notebook_path'}
WRITE = {'Edit': 'file_path', 'MultiEdit': 'file_path', 'Write': 'file_path',
         'NotebookEdit': 'notebook_path'}
# In the project, but they decide what agents and other machines may do.
PROTECTED = ('.git', '.github', '.mcp.json', '.claude/settings.json',
             '.claude/settings.local.json', '.claude/agents',
             '.claude/skills/studio', 'CLAUDE.md', 'AGENTS.md', '.studio')
SECRET = re.compile(r'(^|/)(\.env(\..*)?|credentials.*|.*\.pem|id_[a-z0-9]+)$')
# Where Claude Code lets commands put temporary files ($TMPDIR).
SCRATCH = f'/tmp/claude-{os.getuid()}'


def inside(path, root):
    """The path relative to root, links followed; None if it is outside."""
    full = Path(os.path.realpath(Path(root) / os.path.expanduser(path)))
    try:
        return full.relative_to(os.path.realpath(root))
    except ValueError:
        return None


def _in_scratch(path, root):
    full = os.path.realpath(Path(root) / os.path.expanduser(path))
    return Path(os.path.realpath(SCRATCH)) in Path(full).parents


def protected(relative):
    text = relative.as_posix()
    return any(text == p or text.startswith(p + '/') for p in PROTECTED)


def may_read(path, root, also=()):
    where = inside(path, root)
    if where is None and (_in_scratch(path, root) or any(
            inside(Path(root) / path, a) for a in also)):
        return ALLOW, ''
    if where is None:
        return ASK, f'It reads outside the project: {path}'
    if SECRET.search(where.as_posix()):
        return ASK, f'{path} may hold a secret'
    return ALLOW, ''


def may_write(path, root, only=()):
    if not path:
        return ASK, 'It does not say which file'
    where = inside(path, root)
    if where is None and _in_scratch(path, root):
        return ALLOW, ''
    if where is None:
        return ASK, f'It writes outside the project: {path}'
    if protected(where) or SECRET.search(where.as_posix()):
        return ASK, f'{path} is protected'
    if only and where.parts[0] not in only:
        return ASK, 'This agent does not change the game, only its plan and ' \
                    'notes. A job of another agent can'
    return ALLOW, ''


def decide(tool, data, root, taken=None, only=(), also=()):
    """(ALLOW or ASK, reason) for one action in the folder root.

    taken: {relative path: agent} of files other agents are changing now.
    only: folders and files of root it may write, if not all. also: folders
    outside root it may read.
    """
    if tool.startswith('mcp__studio__'):
        return ALLOW, ''
    if tool in HARMLESS:
        path = data.get('path')
        return may_read(path, root, also) if path else (ALLOW, '')
    if tool in READ:
        return may_read(data.get(READ[tool]) or '', root, also)
    if tool in WRITE:
        path = data.get(WRITE[tool]) or ''
        verdict = may_write(path, root, only)
        other = (taken or {}).get(str(inside(path, root)))
        if verdict[0] == ALLOW and other:
            return ASK, f'{other} is changing {path} right now'
        return verdict
    if tool == 'Bash':
        if data.get('dangerouslyDisableSandbox'):
            return ASK, 'It runs outside the sandbox'
        return may_run(data.get('command') or '', root)
    return ASK, f'{tool} is not on the free list'


def grave(tool, data, root):
    """Whether it waits for the owner also in automatic mode: it leaves the
    sandbox, reaches other people, wants the rights of the administrator,
    touches a secret, or changes what agents may do."""
    if tool in WRITE or tool in READ:
        path = data.get({**WRITE, **READ}[tool]) or ''
        where = inside(path, root)
        return bool(SECRET.search(path)) or (
            tool in WRITE and where is not None and protected(where))
    return tool == 'Bash' and (data.get('dangerouslyDisableSandbox') or any(
        name in ('sudo', 'su', 'doas', 'pkexec', 'gh', 'glab')
        or name == 'git' and _git(rest.split())[:1] == ['push']
        for name, rest in programs(data.get('command') or '')))


# --- Shell ------------------------------------------------------------------

GIT_READERS = {'status', 'log', 'diff', 'show', 'blame', 'ls-files', 'grep',
               'rev-parse', 'shortlog', 'describe', 'ls-tree', 'cat-file',
               'check-ignore', 'merge-base', 'rev-list', 'archive', 'help',
               'clone', '--version'}
# These only read with these words after them, or with none.
GIT_LISTS = {'worktree': {'list'}, 'stash': {'list', 'show'},
             'remote': {'', '-v'}, 'tag': {'', '-l', '--list'},
             'branch': {'', '-a', '-r', '-v', '-vv', '--list', '--contains',
                        '--show-current'}}
# Program: why it asks. An empty reason: only some uses ask, see _judge().
RISKY = {
    **dict.fromkeys(('rm', 'rmdir', 'unlink', 'shred', 'truncate'), ''),
    **dict.fromkeys(('git', 'uv', 'find', 'npm'), ''),
    **dict.fromkeys(('sudo', 'su', 'doas', 'pkexec'),
                    'It wants the rights of the administrator'),
    **dict.fromkeys(('gh', 'glab'), 'It reaches the project on the internet'),
    **dict.fromkeys(('pip', 'pip3', 'pipx', 'pacman', 'yay', 'paru', 'apt',
                     'apt-get', 'flatpak', 'cargo'), 'It installs programs'),
    **dict.fromkeys(('kill', 'pkill', 'killall'), 'It stops programs'),
    **dict.fromkeys(('systemctl', 'systemd-run', 'crontab'),
                    'It starts something that outlives this work'),
}
DELETE = 'It deletes files'
# What may stand before a program: "then", "timeout 5", "A=1", "xargs -0"...
BEFORE = (r'''(?:(?:then|do|else|if|while|until|!|time|env|exec|nohup|command|'''
          r'''nice|stdbuf|xargs|timeout)\s+(?:-\S+\s+)*(?:[\d.]+[smh]?\s+)?'''
          r'''|[A-Za-z_]\w*=\S*\s+)*''')
START = (r'''(?:^|[;&|(\n`{]|\$\(|\b(?:ba|z|da)?sh\s+-\w*c\s*["']'''
         r'''|\b(?:eval|trap|watch|parallel)\s+(?:-\S+\s+)*["']?)\s*''')
PROGRAM = re.compile(START + BEFORE + r'''(?:\\|["']|\S*/)?('''
                     + '|'.join(map(re.escape, RISKY))
                     + r''')(?=["'\s;&|)`]|$)["']?([^;&|\n)`]*)''')
IN_PYTHON = re.compile(r'\b(os\.(remove|unlink|rmdir|removedirs)|rmtree)\b'
                       r'|\.(unlink|rmdir)\(')
# A here-document, and the command that reads it.
HEREDOC = re.compile(r'''^([^\n]*)<<-?[ \t]*(["']?)(\w+)\2([^\n]*)\n(.*?)(?:^\s*\3\s*$|\Z)''',
                     re.M | re.S)
SHELL = re.compile(r'\b(ba|z|da)?sh\b[^|;&]*$')
# Texts in quotes, and what could run one.
QUOTED = re.compile(r"""\\.|"(?:\\.|[^"\\])*"|'[^']*'""", re.S)
RUNS_TEXT = re.compile(r'\b(ba|z|da)?sh\s+(-\w+\s+)*-\w*c\b'
                       r'|\b(eval|trap|watch|parallel)\b')
# D=build/shots; at the start.
ASSIGN = re.compile(r'''\s*([A-Za-z_]\w*)=(["']?)([\w./ -]*)\2\s*(?:;|&&|\n)''')


def programs(command):
    """[(risky program, the text after it)] that a command starts."""
    command = command.replace('\\\n', ' ')
    return [(m[1], m[2]) for m in
            PROGRAM.finditer(_fill_in(_without_texts(command)))]


def may_run(command, root):
    """For a command in the sandbox."""
    for name, rest in programs(command):
        if why := _judge(name, rest.split(), root):
            return ASK, why
    if re.search(r'\bpython', command) and IN_PYTHON.search(command):
        return ASK, DELETE
    return ALLOW, ''


def _judge(name, args, root):
    """Why this program with these arguments asks, or ''."""
    if RISKY[name]:
        return RISKY[name]
    if name == 'git':
        # Another repository, made for a trial, is nobody's.
        if len(args) > 1 and args[0] == '-C' and _throwaway(
                args[1].strip('"\''), root):
            return ''
        args = _git(args)
        known = not args or args[0] in GIT_READERS or (
            (args[1:] or [''])[0] in GIT_LISTS.get(args[0], ()))
        return '' if known else f'git {args[0]} changes the repository'
    if name == 'uv':
        good = not args or args[0] in ('run', 'cache', '--version', 'python')
        return '' if good else 'It installs programs'
    if name == 'npm':
        return 'It installs programs' if {'install', 'i', 'ci', 'add'} & set(
            args) else ''
    if name == 'find':
        return DELETE if '-delete' in args or {'rm', 'unlink'} & set(args) \
            else ''
    targets = [a.strip('"\'') for a in args
               if not a.startswith(('-', '2>', '>'))]
    if targets and all(_throwaway(t, root) for t in targets):
        return ''
    return DELETE


def _git(args):
    """What git is told to do, without its own options before."""
    while args and args[0].startswith('-') and args[0] != '--version':
        args = args[2 if args[0] in ('-C', '-c') else 1:]
    return args


def _throwaway(path, root):
    """In build/ or the scratch folder: nobody misses it."""
    path = path.replace('${TMPDIR}', SCRATCH).replace('$TMPDIR', SCRATCH)
    if '$' in path or '..' in path:
        return False
    full = Path(os.path.realpath(Path(root) / path))
    return any(home in full.parents for home in (
        Path(os.path.realpath(root)) / 'build', Path(SCRATCH)))


def _without_texts(command):
    """Leaves out here-documents and texts in single quotes, such as a pattern
    of grep, unless a shell runs them."""
    def keep(m):
        return m[0] if SHELL.search(m[1]) else f'{m[1]}{m[4]}\n'
    command = HEREDOC.sub(keep, command)
    if RUNS_TEXT.search(command):
        return command
    return QUOTED.sub(lambda m: "''" if m[0][0] == "'" and re.search(
        r'[\s|]', m[0]) else m[0], command)


def _fill_in(command):
    """Puts the values of the first assignments where they are used."""
    names, rest = {}, re.sub(r'^\s*set -\w+\s*(;|&&|\n)', '', command)
    while (m := ASSIGN.match(rest)) and (m[2] or ' ' not in m[3]):
        names[m[1]] = m[3]
        rest = rest[m.end():]
    if not names:
        return command
    return re.sub(r'\$(?:(\w+)|\{(\w+)\})',
                  lambda m: names.get(m[1] or m[2], m[0]), rest)
