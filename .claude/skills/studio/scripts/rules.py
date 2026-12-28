"""What an agent may do without asking the owner.

Free: reading the project, editing its files, running its own tools. All the
rest waits for the owner. When in doubt the answer is ASK, never "allow".

This protects from mistakes. It is not a sandbox: an agent can edit a script of
the project and then run it.
"""
import os
import re
import shlex
from pathlib import Path

ALLOW, ASK = 'allow', 'ask'

# Tools of Claude Code that change nothing.
HARMLESS = {'Glob', 'Grep', 'LS', 'ToolSearch', 'Skill', 'TodoWrite',
            'TaskCreate', 'TaskUpdate', 'TaskList', 'TaskGet', 'TaskOutput',
            'BashOutput', 'WebSearch', 'ListMcpResourcesTool'}
READ = {'Read': 'file_path', 'NotebookRead': 'notebook_path'}
WRITE = {'Edit': 'file_path', 'MultiEdit': 'file_path', 'Write': 'file_path',
         'NotebookEdit': 'notebook_path'}
# In the project, but they decide what agents and other machines may do.
PROTECTED = ('.git', '.github', '.mcp.json', '.claude/settings.json',
             '.claude/settings.local.json', '.claude/agents',
             '.claude/skills/studio', 'CLAUDE.md', 'AGENTS.md', '.studio')
SECRET = re.compile(r'(^|/)(\.env(\..*)?|credentials.*|.*\.pem|id_[a-z0-9]+)$')

# Commands that only read, whatever their arguments, but for these options.
READERS = {
    'ls': (), 'cat': (), 'head': (), 'tail': (), 'wc': (), 'grep': (),
    'cut': (), 'tr': (), 'diff': (), 'echo': (), 'printf': (), 'pwd': (),
    'stat': (), 'file': ('-C', '--compile'), 'du': (), 'basename': (),
    'dirname': (), 'true': (), 'nl': (), 'cmp': (), 'realpath': (),
    'which': (), 'nproc': (), 'free': (),
    'rg': ('--pre', '--hostname-bin'), 'jq': (),
    'sort': ('-o', '--output', '--compress-program', '-T'),
    'find': ('-exec', '-execdir', '-ok', '-okdir', '-delete', '-fprint',
             '-fprint0', '-fprintf', '-fls'),
}
GIT_READERS = {'status', 'log', 'diff', 'show', 'blame', 'ls-files',
               'rev-parse', 'shortlog', 'describe', 'ls-tree', 'cat-file',
               'check-ignore'}
GIT_RISKY = ('--output', '--ext-diff', '--textconv', '--exec')
# Scripts of the project that agents run freely.
TOOLS = re.compile(r'(\./)?(tools/run_tests\.sh'
                   r'|\.claude/skills/[\w-]+/scripts/[\w-]+\.py)')
TESTS = re.compile(r'(\./)?\.claude/skills/[\w-]+/tests(/[\w-]+\.py)?(::\w+)?')
# Packages that `uv run --with` may fetch for the tests; others ask.
PACKAGES = {'pytest', 'numpy', 'scipy', 'pillow', 'shapely',
            'claude-agent-sdk'}
SEPARATORS = {'|', '||', '&&', ';', '\n'}
# D=build/shots; at the start: a short name that no program looks at.
ASSIGN = re.compile(r'''\s*([A-Z]{1,2})=(["']?)([\w./ -]*)\2\s*(?:;|&&|\n)''')
BRACES = re.compile(r'\{([\w-][\w.-]*(?:,[\w-][\w.-]*)+)\}')
# Constructions this small reader of shell does not follow.
OPAQUE = re.compile(r'`|\{|\$\(|\$\{|<\(|>\(|<<|\$[A-Za-z_@*]')


def inside(path, root):
    """The path relative to root, links followed; None if it is outside."""
    full = Path(os.path.realpath(Path(root) / os.path.expanduser(path)))
    try:
        return full.relative_to(os.path.realpath(root))
    except ValueError:
        return None


def protected(relative):
    text = relative.as_posix()
    return any(text == p or text.startswith(p + '/') for p in PROTECTED)


def may_read(path, root):
    where = inside(path, root)
    if where is None:
        return ASK, f'It reads outside the project: {path}'
    if SECRET.search(where.as_posix()):
        return ASK, f'{path} may hold a secret'
    return ALLOW, ''


def may_write(path, root):
    if not path:
        return ASK, 'It does not say which file'
    where = inside(path, root)
    if where is None:
        return ASK, f'It writes outside the project: {path}'
    if protected(where) or SECRET.search(where.as_posix()):
        return ASK, f'{path} is protected'
    return ALLOW, ''


def decide(tool, data, root, taken=None):
    """(ALLOW or ASK, reason) for one action.

    taken: {relative path: agent} of files other agents are changing now.
    """
    if tool.startswith('mcp__studio__'):
        return ALLOW, ''
    if tool in HARMLESS:
        path = data.get('path')
        return may_read(path, root) if path else (ALLOW, '')
    if tool in READ:
        return may_read(data.get(READ[tool]) or '', root)
    if tool in WRITE:
        path = data.get(WRITE[tool]) or ''
        verdict = may_write(path, root)
        other = (taken or {}).get(str(inside(path, root)))
        if verdict[0] == ALLOW and other:
            return ASK, f'{other} is changing {path} right now'
        return verdict
    if tool == 'Bash':
        if data.get('dangerouslyDisableSandbox'):
            return ASK, 'It wants to leave the sandbox'
        return may_run(data.get('command') or '', root)
    return ASK, f'{tool} is not on the free list'


# --- Shell ------------------------------------------------------------------

def may_run(command, root):
    """Free only if every part is a known reader or a tool of the project."""
    command = _fill_in(command)
    if OPAQUE.search(_active(command)):
        return ASK, 'The command has parts that cannot be checked'
    try:
        lexer = shlex.shlex(command.replace('\\\n', ' ').replace('\n', ' ; '),
                            posix=True, punctuation_chars='();<>|&')
        lexer.whitespace_split = True
        lexer.commenters = ''
        words = list(lexer)
    except ValueError:
        return ASK, 'The command could not be read'
    part = []
    for word in [*words, ';']:
        if word in SEPARATORS:
            if part:
                verdict = _may_run_one(part, root)
                if verdict[0] != ALLOW:
                    return verdict
            part = []
        else:
            part.extend(_expand(word))
    return ALLOW, ''


def _fill_in(command):
    """Puts the values of the first assignments where they are used."""
    names = {}
    while (m := ASSIGN.match(command)) and (m[2] or ' ' not in m[3]):
        names[m[1]] = m[3]
        command = command[m.end():]
    if not names or "'" in command:             # not used inside '...'
        return command
    return re.sub(r'(?<!\\)\$(?:(\w+)|\{(\w+)\})',
                  lambda m: names.get(m[1] or m[2], m[0]), command)


def _active(command):
    """The command without what is inert: '...' and names in {a,b}."""
    out, quote, i = [], '', 0
    while i < len(command):
        c = command[i]
        if quote != "'" and c == '\\':
            out.append(command[i:i + 2])
            i += 2
            continue
        if c in '"\'' and quote in ('', c):
            quote = '' if quote else c
        elif quote != "'":
            out.append(c)
        i += 1
    return BRACES.sub('', ''.join(out))


def _expand(word):
    """a{b,c} -> ab ac"""
    m = BRACES.search(word)
    if not m:
        return [word]
    return [w for name in m[1].split(',')
            for w in _expand(word[:m.start()] + name + word[m.end():])]


def _may_run_one(words, root):
    words, verdict = _redirections(words, root)
    if verdict[0] != ALLOW or not words:
        return verdict
    if any(set(w) & set('();<>|&') and set(w) <= set('();<>|&')
           for w in words):
        return ASK, 'The command has parts that cannot be checked'
    name, args = words[0], words[1:]
    if name == 'timeout' and len(args) > 1 and re.fullmatch(r'\d+[smh]?',
                                                            args[0]):
        return _may_run_one(args[1:], root)
    if name == 'time' and args and not args[0].startswith('-'):
        return _may_run_one(args, root)
    if name == 'cd':
        # Later paths would be relative to somewhere else.
        good = len(args) == 1 and inside(args[0], root) == Path('.')
        return (ALLOW, '') if good else (ASK, 'It leaves the project folder')
    if name == 'set' and args == ['-e']:
        return ALLOW, ''
    if name in ('mkdir', 'cp'):
        return _makes(name, args, root)
    if name in READERS:
        for a in args:
            if any(a == r or a.startswith(r + '=') or
                   (len(r) == 2 and a.startswith(r)) for r in READERS[name]):
                return ASK, f'{name} {a} can change things'
        return _reads(args, root)
    if name == 'sed':
        plain = (len(args) >= 2 and args[0] == '-n'
                 and re.fullmatch(r'[\d,$;p ]+', args[1])
                 and not any(a.startswith('-') for a in args[2:]))
        return _reads(args[2:], root) if plain else (
            ASK, 'sed can change files')
    if name == 'git':
        if not args or args[0] not in GIT_READERS:
            return ASK, f'git {args[0] if args else ""} is not on the free list'
        if any(a.startswith(GIT_RISKY) for a in args):
            return ASK, 'This git option can run or write something'
        return _reads(args[1:], root)
    return _project_tool(words)


def _makes(name, args, root):
    """New folders, and copies of single files, inside the project."""
    if name == 'mkdir' and args[:1] == ['-p']:
        args = args[1:]
    if any(a.startswith('-') for a in args) \
            or len(args) < (2 if name == 'cp' else 1):
        return ASK, f'{name} with these options is not on the free list'
    if name == 'mkdir':
        written = args
    else:
        *sources, target = args
        for a in sources:
            if (verdict := may_read(a, root))[0] != ALLOW:
                return verdict
        # The target may be a folder.
        written = [target, *(f'{target}/{Path(a).name}' for a in sources)]
    for path in written:
        if any(c in path for c in '*?[') or \
                (verdict := may_write(path, root))[0] != ALLOW:
            return ASK, f'{name} writes where it may not: {path}'
    if name == 'cp' and any(c in a for a in args for c in '*?['):
        return ASK, 'cp with a pattern is not on the free list'
    return ALLOW, ''


def _project_tool(words):
    why = ASK, f'{words[0]} is not on the free list'
    if TOOLS.fullmatch(words[0]):
        return ALLOW, ''
    if words[0] == 'python3':
        good = len(words) > 1 and TOOLS.fullmatch(words[1])
        return (ALLOW, '') if good else why
    if words[:2] != ['uv', 'run']:
        return why
    rest = words[2:]
    while rest and rest[0] in ('-q', '--offline'):
        rest = rest[1:]
    if rest and TOOLS.fullmatch(rest[0]):
        return ALLOW, ''
    while len(rest) > 1 and rest[0] == '--with':
        names = {re.split('[<>=]', p)[0] for p in rest[1].split(',')}
        if not names <= PACKAGES:
            return why
        rest = rest[2:]
    if rest and rest[0] == 'pytest':
        targets = [w for w in rest[1:] if '/' in w]
        if targets and all(TESTS.fullmatch(t) for t in targets):
            return ALLOW, ''
    return why


def _redirections(words, root):
    """Takes "> file" and the like out, and checks what they write."""
    kept, i = [], 0
    while i < len(words):
        w = words[i]
        if set(w) <= set('<>&') and ('<' in w or '>' in w):
            if i + 1 == len(words):
                return kept, (ASK, 'The command could not be read')
            target = words[i + 1]
            if kept and kept[-1] in ('1', '2'):
                kept.pop()                      # the 2 of 2> file
            if not (w == '>&' and target in ('1', '2')) \
                    and target != '/dev/null':
                check = may_write if '>' in w else may_read
                verdict = check(target, root)
                if verdict[0] != ALLOW:
                    return kept, verdict
            i += 2
            continue
        kept.append(w)
        i += 1
    return kept, (ALLOW, '')


def _reads(args, root):
    """Every argument that looks like a path must be readable."""
    for a in args:
        value = a.split('=', 1)[-1] if a.startswith('-') else a
        if ('/' in value or value.startswith(('~', '.'))
                or SECRET.search(value)):
            # A pattern such as "a/b" of grep counts as a path inside.
            verdict = may_read(value, root)
            if verdict[0] != ALLOW:
                return verdict
    return ALLOW, ''
