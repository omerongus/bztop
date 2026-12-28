"""Notes from the owner and questions from agents.

They live in one file of the repository, so they outlast a conversation and
reach the other machine. The page, agents in the page and agents in a terminal
all use them. Pictures stay on the machine that made them (places.files()).

A question: {id, date, agent, module, text, options, answered, choice,
comment, read}. An option: {title, detail, picture, show}, where `show` is what
the module needs to display it. A note: {id, date, agent, text, attach, done,
reply, read}.
"""
import json
import re
import shutil
import time
import uuid
from contextlib import contextmanager
from pathlib import Path

import places

POLL = 1.0                                      # seconds between looks in wait
PICTURES = {'.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg',
            '.gif': 'image/gif', '.webp': 'image/webp'}


def load():
    if places.TALK.exists():
        return json.loads(places.TALK.read_text())
    return {'notes': [], 'questions': []}


@contextmanager
def changing():
    """The notes and questions, saved when the block ends well."""
    with places.locked('talk'):
        talk = load()
        yield talk
        places.write(places.TALK, talk)


def find(items, number):
    for item in items:
        if item['id'] == number:
            return item
    raise ValueError(f'There is no number {number}.')


def _next(items):
    return max((i['id'] for i in items), default=0) + 1


def keep_picture(path):
    """Copies a picture where the page can show it; returns its name."""
    path = Path(path)
    if path.suffix.lower() not in PICTURES:
        raise ValueError(f'{path} is not a picture '
                         f'({", ".join(PICTURES)}).')
    if not path.is_file():
        raise ValueError(f'There is no picture {path}.')
    name = f'{uuid.uuid4().hex[:12]}{path.suffix.lower()}'
    shutil.copyfile(path, places.files() / name)
    return name


def picture_path(name):
    if not re.fullmatch(r'[0-9a-f]{12}\.\w+', name):
        raise ValueError('That is not the name of a picture.')
    path = places.files() / name
    if not path.exists():
        raise ValueError('This picture is on another machine.')
    return path


# --- Notes ------------------------------------------------------------------

def add_note(agent, text, attach=None):
    if not text.strip() and not attach:
        raise ValueError('The note is empty.')
    with changing() as talk:
        number = _next(talk['notes'])
        talk['notes'].append({
            'id': number, 'date': time.strftime('%F %H:%M'), 'agent': agent,
            'text': text.strip(), 'attach': attach, 'done': False,
            'reply': '', 'read': False})
    return number


def change_note(number, **changes):
    with changing() as talk:
        note = find(talk['notes'], number)
        note.update(changes)
        return dict(note)


def withdraw(agent):
    """Nobody waits for these answers any more: their job is over."""
    if not any(q['agent'] == agent and not q['answered']
               for q in load()['questions']):
        return                                  # leave the file alone
    with changing() as talk:
        for q in talk['questions']:
            if q['agent'] == agent and not q['answered']:
                q.update(answered=True, read=True, comment='(withdrawn)')


def note_text(n):
    lines = [f'Note {n["id"]} for {n["agent"]} ({n["date"]}'
             f'{", done" if n["done"] else ""}): {n["text"]}']
    if n['attach']:
        lines.append(f'  about: {n["attach"]["text"]}')
    if n['reply']:
        lines.append(f'  replied: {n["reply"]}')
    return '\n'.join(lines)


# --- Questions --------------------------------------------------------------

def add_question(agent, text, options, module=''):
    """options: titles, or {title, detail, picture, show}. Returns its number.
    An option's picture is a path; it is copied."""
    if not text.strip():
        raise ValueError('The question has no text.')
    ready = []
    for o in options:
        o = {'title': o} if isinstance(o, str) else o
        ready.append({'title': o['title'], 'detail': o.get('detail') or '',
                      'picture': keep_picture(o['picture'])
                      if o.get('picture') else '', 'show': o.get('show')})
    with changing() as talk:
        number = _next(talk['questions'])
        talk['questions'].append({
            'id': number, 'date': time.strftime('%F %H:%M'), 'agent': agent,
            'module': module, 'text': text.strip(), 'options': ready,
            'answered': False, 'choice': None, 'comment': '', 'read': False})
    return number


def answer(number, choice, comment=''):
    """choice: index of an option, or None for none of them. Returns the
    question."""
    with changing() as talk:
        q = find(talk['questions'], number)
        if q['answered']:
            raise ValueError(f'Question {number} already has an answer.')
        if choice is not None and not 0 <= choice < len(q['options']):
            raise ValueError(f'Question {number} has no option {choice}.')
        if choice is None and not q['options'] and not comment.strip():
            raise ValueError('Write an answer first.')
        q.update(answered=True, choice=choice, comment=comment.strip())
        return dict(q)


def answer_text(q):
    if q['choice'] is not None:
        words = q['options'][q['choice']]['title']
        words += f'. Comment: {q["comment"]}' if q['comment'] else ''
    elif q['options']:
        words = 'none of these' + (f': {q["comment"]}' if q['comment'] else '')
    else:
        words = q['comment']
    return words


# --- For agents in a terminal -----------------------------------------------

def news(agent=None):
    """What the owner sent since the last look; it then counts as read."""
    def new(item):
        return (not item['read'] and item.get('answered', True)
                and agent in (None, item['agent']))
    if not any(new(i) for part in load().values() for i in part):
        return []                               # leave the file alone
    lines = []
    with changing() as talk:
        for n in filter(new, talk['notes']):
            lines.append(note_text(n))
        for q in filter(new, talk['questions']):
            lines.append(f'Answer to question {q["id"]} "{q["text"]}": '
                         f'{answer_text(q)}')
        for item in [i for part in talk.values() for i in part if new(i)]:
            item['read'] = True
    return lines


def wait(agent=None):
    while not (lines := news(agent)):
        time.sleep(POLL)
    return lines
