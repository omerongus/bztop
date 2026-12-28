"""The Art page: a unit now and before, sliders, and spots to point at."""
import json
import time
import uuid

import places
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


GET = {'setup': setup, 'version': version, 'frame': frame}
POST = {'mark': mark, 'save': save}
