"""The Matches page: how whole matches go, AI against AI."""
import threading

import matches

playing = threading.Lock()                      # one run of the page at once


def setup(q):
    return {'runs': matches.saved(), 'maps': matches.maps()}


def run(q):
    data = matches.load(q['name'])
    old = matches.load(q['against']) if q.get('against') else None
    return {'text': matches.describe(data, old), 'matches': [
        {'map': m['map'], 'seed': m['seed'], 'winner': m['winner'],
         'seconds': m['seconds'], 'stuck': len(m['stuck']),
         'blue': [s['blue']['worth'] for s in m['samples']],
         'red': [s['red']['worth'] for s in m['samples']]}
        for m in data['matches']]}


def play(q):
    with playing:
        where = [q['map']] if q['map'] else list(matches.maps())
        data = {'changes': {}, 'difficulty': 1,
                'matches': matches.play(where, int(q['seeds']))}
        return {'name': matches.fights.save_run('page', data, matches.KIND)}


GET = {'setup': setup, 'run': run}
POST = {'play': play}
