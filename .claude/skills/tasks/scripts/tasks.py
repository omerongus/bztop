#!/usr/bin/env python3
"""The tasks of the project: reads and changes TODO.md, and nothing else in it.

  tasks.py list                           what is open, by section
  tasks.py list --all                     also what is done
  tasks.py show 5.2                       one task, as it is written
  tasks.py done 6.4                       tick it
  tasks.py open 6.4                       untick it
  tasks.py note 5.2 "**Left:** the Brute" add a line to it
  tasks.py add 6 "More music. S. *New*"   a new task at the end of section 6
  tasks.py edit 6.4 "New text. M. *New*"  write its text again
  tasks.py move 6.4 6.6                   put 6.4 right before 6.6
  tasks.py hand 6.4 design                remember who has it

A task is "- [ ] **5.2** text", with its further lines indented by two spaces.
"""
import argparse
import re
import sys
import textwrap
import time
from pathlib import Path

sys.path.append(str(Path(__file__).resolve().parents[2] / 'studio/scripts'))
import places  # noqa: E402

FILE = places.ROOT / 'TODO.md'
WIDTH = 79                                      # columns of TODO.md
START = re.compile(r'- \[([ xX])\] (.*)')
NUMBER = re.compile(r'\*\*(\d+\.\d+)\*\* ?')
SIZE = re.compile(r'(?:^|\s)([SML](?:-[SML])?)(?=[.,]\s|[.,]$)')
SOURCE = re.compile(r'(?<!\*)\*([^*]+)\*(?!\*)')
STATUS = re.compile(r'(?=\*\*(?:Done|Left|Checked|Note)\b)')


# --- Reading ----------------------------------------------------------------

def read():
    """The tasks of TODO.md, in its order:
    {id, section, done, text, size, source, owner, raw, first, last}.

    first and last are its lines in the file; raw is what stands there."""
    lines = FILE.read_text().split('\n')
    found, section, i = [], '', 0
    while i < len(lines):
        if lines[i].startswith('## '):
            section = lines[i][3:].strip()
        start = START.match(lines[i])
        if not start:
            i += 1
            continue
        last = i
        while last + 1 < len(lines) and lines[last + 1].startswith('  '):
            last += 1
        raw = '\n'.join(lines[i:last + 1])
        text = ' '.join([start[2], *(x.strip() for x in lines[i + 1:last + 1])])
        number = NUMBER.match(text)
        text = text[number.end():] if number else text
        main = STATUS.split(text)[0]
        size, sources = SIZE.search(main), SOURCE.findall(text)
        found.append({
            'id': number[1] if number else f'line {i + 1}',
            'section': section, 'done': start[1] != ' ', 'text': text,
            'size': size[1] if size else '',
            'source': sources[-1] if sources else '',
            'owner': '(owner)' in text, 'raw': raw, 'first': i, 'last': last})
        i = last + 1
    return found


def sections():
    """The headings that hold tasks, or are numbered to hold them."""
    return [x[3:].strip() for x in FILE.read_text().split('\n')
            if re.match(r'## \d+\.', x)]


def find(number, seen=None):
    """seen: the text the caller knows. Refuses if somebody changed it."""
    for t in read():
        if t['id'] == number:
            if seen is not None and seen != t['raw']:
                raise ValueError(f'Task {number} changed meanwhile. '
                                 'Look at it again.')
            return t
    raise ValueError(f'TODO.md has no task {number}. See: tasks.py list')


# --- Changing ---------------------------------------------------------------

def _replace(first, last, new):
    """Writes the lines new in place of first..last (last not included)."""
    lines = FILE.read_text().split('\n')
    lines[first:last] = new
    tmp = FILE.with_name(FILE.name + '.tmp')
    tmp.write_text('\n'.join(lines))
    tmp.replace(FILE)


def _wrapped(text, first='  '):
    return textwrap.wrap(' '.join(text.split()), WIDTH, initial_indent=first,
                         subsequent_indent='  ', break_long_words=False,
                         break_on_hyphens=False)


def tick(number, done, seen=None):
    with places.locked('tasks'):
        t = find(number, seen)
        line = t['raw'].split('\n')[0]
        _replace(t['first'], t['first'] + 1,
                 [f'- [{"x" if done else " "}]{line[5:]}'])
        if done:
            _hand(number, None)


def note(number, text):
    if not text.strip():
        raise ValueError('The note is empty.')
    with places.locked('tasks'):
        t = find(number)
        _replace(t['last'] + 1, t['last'] + 1, _wrapped(text))


def edit(number, text, seen=None):
    """Writes the text again. Lines that start with "**Left:**" and the like
    stay on lines of their own."""
    parts = [p for p in STATUS.split(' '.join(text.split())) if p.strip()]
    if not parts:
        raise ValueError('A task needs a text.')
    with places.locked('tasks'):
        t = find(number, seen)
        mark = '' if number.startswith('line') else f'**{number}** '
        new = _wrapped(mark + parts[0], t['raw'][:6])
        for p in parts[1:]:
            new += _wrapped(p)
        _replace(t['first'], t['last'] + 1, new)


def add(section, text):
    """section: its number. Returns the number of the new task."""
    if not text.strip():
        raise ValueError('A task needs a text.')
    with places.locked('tasks'):
        lines = FILE.read_text().split('\n')
        head = [i for i, x in enumerate(lines)
                if x.startswith(f'## {section}.')]
        if not head:
            raise ValueError(f'TODO.md has no section {section}. It has: '
                             + '; '.join(sections()))
        every, there = read(), lines[head[0]][3:].strip()
        used = [int(m[1]) for m in re.finditer(
            rf'\*\*{section}\.(\d+)\*\*', '\n'.join(lines))]
        number = f'{section}.{max(used, default=0) + 1}'
        mine = [t for t in every if t['section'] == there]
        at = mine[-1]['last'] + 1 if mine else head[0] + 1
        new = _wrapped(f'**{number}** {text}', '- [ ] ')
        _replace(at, at, new if mine else ['', *new])
    return number


def move(number, before, seen=None):
    """Puts a task right before another one of the same section, or at the
    end of its section with before=None. The order is the priority."""
    with places.locked('tasks'):
        t = find(number, seen)
        if before == number:
            return
        if before is None:
            others = [o for o in read() if o['section'] == t['section']]
            at = others[-1]['last'] + 1
        else:
            other = find(before)
            if other['section'] != t['section']:
                raise ValueError('Tasks move only inside their section, '
                                 'because their number names it.')
            at = other['first']
        lines = t['raw'].split('\n')
        if at > t['first']:                     # later one first: no shift
            _replace(at, at, lines)
            _replace(t['first'], t['last'] + 1, [])
        else:
            _replace(t['first'], t['last'] + 1, [])
            _replace(at, at, lines)


# --- Who has a task ---------------------------------------------------------

def handed():
    """{task: {agent, date}}, kept next to the notes of the studio."""
    path = places.TALK.with_name('tasks.json')
    return places.read(path, {})


def _hand(number, agent):
    who = handed()
    if agent:
        who[number] = {'agent': agent, 'date': time.strftime('%F')}
    elif not who.pop(number, None):
        return
    places.write(places.TALK.with_name('tasks.json'), who)


def hand(number, agent):
    """agent: its name, or None when nobody has it any more."""
    with places.locked('tasks'):
        find(number)
        if agent and not (places.AGENTS / f'{agent}.md').exists():
            names = sorted(p.stem for p in places.AGENTS.glob('*.md'))
            raise ValueError(f'There is no agent {agent}. There are: '
                             + ', '.join(names))
        _hand(number, agent)


# --- Commands ---------------------------------------------------------------

def short(text, limit=110):
    plain = re.sub(r'\*+|`', '', STATUS.split(text)[0])
    return textwrap.shorten(plain, limit, placeholder=' ...')


def print_list(everything):
    who, section = handed(), None
    for t in read():
        if t['done'] and not everything:
            continue
        if t['section'] != section:
            section = t['section']
            print(f'\n{section}')
        has = f' [{who[t["id"]]["agent"]}]' if t['id'] in who else ''
        print(f'  {"x" if t["done"] else " "} {t["id"]}{has}  '
              f'{short(t["text"])}')


def parser():
    p = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = p.add_subparsers(dest='command', required=True)

    def command(name, *args):
        c = commands.add_parser(name)
        for a in args:
            c.add_argument(a)
        return c
    command('list').add_argument('--all', action='store_true')
    command('show', 'task')
    command('done', 'task')
    command('open', 'task')
    command('note', 'task', 'text')
    command('edit', 'task', 'text')
    command('add', 'section', 'text')
    command('move', 'task', 'before')
    command('hand', 'task', 'agent')
    return p


def main():
    o = parser().parse_args()
    try:
        if o.command == 'list':
            return print_list(o.all)
        if o.command == 'add':
            o.task = add(o.section, o.text)
        elif o.command in ('done', 'open'):
            tick(o.task, o.command == 'done')
        elif o.command == 'note':
            note(o.task, o.text)
        elif o.command == 'edit':
            edit(o.task, o.text)
        elif o.command == 'move':
            move(o.task, o.before)
        elif o.command == 'hand':
            hand(o.task, o.agent)
        print(find(o.task)['raw'])
    except ValueError as e:
        sys.exit(str(e))


if __name__ == '__main__':
    main()
