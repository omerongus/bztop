"""The Balance page: tables of who beats whom, and fights to try and watch."""
import threading

import balance
import fights

fighting = threading.Lock()                     # one fight of the page at once


def setup(q):
    return {'factions': fights.factions(), 'units': fights.units(),
            'runs': fights.saved_runs()}


def table(q):
    run = fights.load_run(q['name'])
    return dict(run, order=balance.order(run))


def replay(q):
    path = balance.replay_file(q['name'])
    if not path.exists():
        raise ValueError('This fight was recorded on another machine. '
                         'Press Fight to run it again.')
    return path.read_bytes(), 'application/json'


def fight(q):
    changes = {k: float(v) for k, v in q['changes'].items()}
    with fighting:
        units = fights.units(changes)
        a, b = fights.armies(q['a'], q['b'], units)
        result, film = fights.duel(a, b, balance.SEEDS, changes, record=True)
    return {'army_a': a, 'army_b': b, 'result': result, 'film': film,
            'scrap_a': fights.scrap_of(a, units),
            'scrap_b': fights.scrap_of(b, units)}


GET = {'setup': setup, 'table': table, 'replay': replay,
       'runs': lambda q: fights.saved_runs()}
POST = {'fight': fight}
