"""Notes from the owner and questions from agents, shared by page and commands.

All in one file of the repo, so it survives between sessions and machines.
Recorded fights that go with a question stay in .balance/, not in git.
"""
import json
import time
from contextlib import contextmanager

import fights

FILE = fights.ROOT / 'docs/design/balance-notes.json'
SCRATCH = fights.ROOT / '.balance'
POLL = 1.0                                      # seconds between looks in wait


def load():
    if FILE.exists():
        return json.loads(FILE.read_text())
    return {'notes': [], 'questions': []}


@contextmanager
def changing():
    """The conversation, saved when the block ends well."""
    with fights.locked(SCRATCH / 'lock'):
        talk = load()
        yield talk
        FILE.parent.mkdir(parents=True, exist_ok=True)
        tmp = FILE.with_suffix('.tmp')
        tmp.write_text(json.dumps(talk, indent=1, ensure_ascii=False) + '\n')
        tmp.replace(FILE)


def find(items, number):
    for item in items:
        if item['id'] == number:
            return item
    raise ValueError(f'There is no number {number}.')


def add_note(text, about='', changes=None):
    """A note of the owner, on a fight (about) and with tried numbers."""
    if not text.strip() and not changes:
        raise ValueError('The note is empty.')
    with changing() as talk:
        talk['notes'].append({
            'id': len(talk['notes']) + 1, 'date': time.strftime('%F %H:%M'),
            'text': text.strip(), 'about': about, 'changes': changes or {},
            'read': False, 'done': False, 'reply': ''})


def add_question(text, options, about=''):
    """options: [{title, changes, result}]. Returns its number."""
    with changing() as talk:
        number = len(talk['questions']) + 1
        talk['questions'].append({
            'id': number, 'date': time.strftime('%F %H:%M'), 'text': text,
            'about': about, 'options': options, 'answered': False,
            'choice': None, 'comment': '', 'read': False})
    return number


def answer(number, choice, comment=''):
    """choice: index of an option, or None for none of them."""
    with changing() as talk:
        q = find(talk['questions'], number)
        if choice is not None and not 0 <= choice < len(q['options']):
            raise ValueError(f'Question {number} has no option {choice}.')
        q.update(answered=True, choice=choice, comment=comment.strip(),
                 read=False)


def reply(number, text):
    with changing() as talk:
        find(talk['notes'], number)['reply'] = text


def set_done(number, done=True):
    with changing() as talk:
        find(talk['notes'], number)['done'] = done


def describe_note(n):
    lines = [f'Note {n["id"]} ({n["date"]}{", done" if n["done"] else ""})'
             + (f' on {n["about"]}' if n['about'] else '') + f': {n["text"]}']
    if n['changes']:
        lines.append('  tried: ' + ' '.join(
            f'{k}={v:g}' for k, v in n['changes'].items()))
    if n['reply']:
        lines.append(f'  replied: {n["reply"]}')
    return '\n'.join(lines)


def describe_answer(q):
    chosen = ('none of these' if q['choice'] is None
              else q['options'][q['choice']]['title'])
    return (f'Answer to question {q["id"]} "{q["text"]}": {chosen}'
            + (f'. Comment: {q["comment"]}' if q['comment'] else ''))


def news():
    """What the owner sent since the last look; it then counts as read."""
    unread = [i for part in load().values() for i in part
              if not i['read'] and i.get('answered', True)]
    if not unread:                              # leave the file alone
        return []
    with changing() as talk:
        lines = []
        for n in talk['notes']:
            if not n['read']:
                lines.append(describe_note(n))
                n['read'] = True
        for q in talk['questions']:
            if q['answered'] and not q['read']:
                lines.append(describe_answer(q))
                q['read'] = True
    return lines


def wait():
    while not (lines := news()):
        time.sleep(POLL)
    return lines
