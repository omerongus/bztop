"""The Playtest page: play a situation of the real game, look, and point."""
import re
import threading

import playtest

playing = threading.Lock()                      # one recorded play at once
by_hand = {}                                    # folder name -> process


def setup(q):
    return {'situations': playtest.situations(), 'cameras': playtest.CAMERAS,
            'units': playtest.units(), 'defaults': playtest.DEFAULTS,
            'longest': playtest.MOST_SECONDS}


def plays(q):
    return {'plays': playtest.saved(), 'open': list(by_hand)}


def play(q):
    if not playing.acquire(blocking=False):
        raise ValueError('Another play is being recorded. Wait for it.')
    try:
        return page_view(playtest.play(q['situation'], q['options']))
    finally:
        playing.release()


def window(q):
    """The owner plays. The play is saved when the window closes."""
    if by_hand:
        raise ValueError('The game window is open already.')
    process, folder = playtest.window(q['situation'], q['options'])
    by_hand[folder.name] = process

    def wait():
        code = process.wait()
        try:
            playtest.finish(folder, q['situation'], q['options'], code)
        finally:
            by_hand.pop(folder.name)
    threading.Thread(target=wait, daemon=True).start()
    return {'id': folder.name}


def one(q):
    return page_view(playtest.load(q['id']))


def page_view(p):
    """Without the units of every moment: the page asks for a spot."""
    return {**p, 'moments': [{'file': m['file'], 'time': m['time']}
                             for m in p['moments']]}


def file(q):
    name = q['name']
    kind = {'mp4': 'video/mp4', 'jpg': 'image/jpeg'}.get(name[-3:])
    if not kind or not re.fullmatch(r'\w+\.\w{3}', name):
        raise ValueError('That is not a file of a play.')
    playtest.load(q['id'])
    path = playtest.plays() / re.sub(r'[^\w-]', '', q['id']) / name
    if not path.exists():
        raise ValueError(f'The play has no {name}.')
    return path.read_bytes(), kind


def mark(q):
    return playtest.mark(q['id'], q['second'], q['x'], q['y'])


GET = {'setup': setup, 'plays': plays, 'one': one, 'file': file}
POST = {'play': play, 'window': window, 'mark': mark}
