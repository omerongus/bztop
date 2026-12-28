"""The Maps page: a map from above with its scrap, routes and narrow places."""
import io
import threading

import game
import maps

reading = threading.Lock()                      # one map at once
known = {}                                      # (map, stamp) -> its scan


def scan(name, version):
    # The files of a map are many: any change of the game reads it again.
    files = game._working()[0] if not version else game.commit(version)
    key = name, str(hash(str(files)))
    with reading:
        if key not in known:
            if len(known) > 20:
                known.clear()
            known[key] = maps.scan(name, version)
        return known[key]


def setup(q):
    return {'maps': maps.maps(), 'layers': maps.LAYERS}


def check(q):
    data = scan(q['map'], '')
    now = maps.judge(data)
    old = maps.judge(scan(q['map'], 'HEAD')) if q.get('compare') else None
    return {'text': maps.describe(q['map'], now, old), 'area': data['area']}


def picture(q):
    data = scan(q['map'], q.get('version', ''))
    out = io.BytesIO()
    maps.draw(data, maps.judge(data),
              tuple(x for x in q['layers'].split(',') if x)).save(out, 'PNG')
    return out.getvalue(), 'image/png'


def spot(q):
    """What is at a place, for the agent."""
    data = scan(q['map'], '')
    grid = maps.Grid(data)
    i = grid.index((q['x'], q['y']))
    kind = data['kinds'][data['ground'][i]]
    near = min(data['fields'], default=None, key=lambda f: maps.math.dist(
        f['at'], (q['x'], q['y'])))
    text = (f'({q["x"]}, {q["y"]}) of {q["map"]}: '
            + ('open' if data['open'][i] else 'closed')
            + (f', {kind}' if kind else '') + f', {data["height"][i]} px high'
            + (f'; the nearest scrap is {near["name"]} at '
               f'{tuple(near["at"])}' if near else ''))
    return {'text': text}


GET = {'setup': setup, 'check': check, 'picture': picture}
POST = {'spot': spot}
