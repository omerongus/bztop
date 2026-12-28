"""The Art page: units with sliders, screens of the real game, both now and
before, and spots to point at."""
import json
import threading
import time
import uuid
from collections import defaultdict
from pathlib import Path

import game
import places
import screens
import workbench as wb

COMMITS = 20                                    # versions offered as "before"

wb.trace_parts()
studio = wb.Studio()


def setup(q):
    lists = [str((wb.SFGFX / f'{m}.py').relative_to(wb.ROOT))
             for m in wb.LISTS]
    log = wb.git('log', f'-{COMMITS}', '--format=%h%x09%ad %s',
                 '--date=short', '--', *lists).decode().splitlines()
    with studio.lock:
        pools = {n: {k: v[0] for k, v in p.items()}
                 for n, p in studio.now.pools().items()}
    return {'pools': pools, 'commits': [c.split('\t', 1) for c in log],
            'grounds': wb.grounds(), 'damage': wb.DAMAGE, 'start': 'brute'}


def version(q):
    head = wb.git('rev-parse', 'HEAD')          # "last commit" moves with it
    return str(hash((head, frozenset(studio.stamps().items()))))


def frame(q):
    with studio.lock:
        began = time.perf_counter()
        studio.refresh()
        out = studio.draw(
            q['key'], q['view'], q.get('ref', ''), q.get('team', 'blue'),
            float(q.get('heading', 0)), q.get('ground', 'plain'),
            int(q.get('damage', 0)), json.loads(q.get('knobs', '{}')),
            [i / wb.MOTION for i in range(wb.MOTION)]
            if q.get('motion') else None)
        out['ms'] = round((time.perf_counter() - began) * 1000)
    return out


def mark(q):
    """What the owner points at, as text and a picture for the agent."""
    with studio.lock:
        studio.refresh()
        text, picture = wb.marked(studio, q['key'], q.get('x'), q.get('y'),
                                  q.get('strokes', []), q.get('values', {}),
                                  q.get('team', 'blue'))
    name = f'{uuid.uuid4().hex[:12]}.png'
    picture.save(places.files() / name)
    return {'text': text, 'picture': name}


def save(q):
    with studio.lock:
        wb.save_knobs(q['values'])
    return {}


# --- Screens ----------------------------------------------------------------

shooting = defaultdict(threading.Lock)          # one per version of the game


def screen_list(q):
    return {'screens': [{'key': k, 'title': s['title'], 'group': s['group']}
                        for k, s in screens.screens().items()],
            'commits': screens.versions(COMMITS)}


def screen_stamp(q):
    """Changes with what the picture would show. Also today's drafts."""
    return {'stamp': screens.stamp(q.get('version', '')),
            'drafts': game.drafts()}


def screen(q):
    """One screen: its picture (a name for `picture`), panels and units."""
    with shooting[q.get('version', '')]:
        shot = screens.shoot(q['key'], q.get('version', ''))
    return {**shot, 'picture': Path(shot['picture']).name,
            'choices': list(dict.fromkeys(
                p['type'] for p in screens.panels(shot)))}


def picture(q):
    file = places.LOCAL / 'screens' / Path(q['name']).name
    if file.suffix != '.png' or not file.is_file():
        raise ValueError('That picture is gone. Reload the page.')
    return file.read_bytes(), 'image/png'


def difference(q):
    """The part that changed between two versions, or null."""
    box = screens.changed(*(screens.shoot(q['key'], q.get(v, ''))
                            for v in ('before', 'now')))
    return box and list(box)


def mark_screen(q):
    text, marked = screens.marked(q['screen'], q.get('now', ''),
                                  q.get('spots', []), q.get('strokes', []),
                                  q.get('panel', ''))
    name = f'{uuid.uuid4().hex[:12]}.png'
    marked.save(places.files() / name)
    return {'text': text, 'picture': name}


GET = {'setup': setup, 'version': version, 'frame': frame,
       'screen_list': screen_list, 'screen_stamp': screen_stamp,
       'screen': screen, 'picture': picture, 'difference': difference}
POST = {'mark': mark, 'save': save, 'mark_screen': mark_screen}
