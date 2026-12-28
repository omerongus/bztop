#!/usr/bin/env python3
"""Measure and tune the balance between units and factions of BZTOP.

Fights run in the real game (AI against AI, open flat ground), in parallel and
without a window. The score of a fight goes from -1 (a is wiped out, b is
untouched) to +1. Numbers changed with --set last for one command only.

examples:
  balance.py units                         every unit's numbers and paper power
  balance.py duel brute light_tank         a fight at equal scrap
  balance.py duel "3 heavy_tank + 2 scout" "12 skitter"
  balance.py duel brute light_tank --set brute.max_health=300 scythes.damage=60
  balance.py price skitter heavy_tank      scrap of a that holds 1 scrap of b
  balance.py matrix --save before          every pair; saved in runs/
  balance.py matrix --between brood core_guard --against last
  balance.py goals                         match-ups the owner decided
  balance.py apply brute.max_health=300    write numbers into the .tres files
  balance.py page                          the owner's page
  balance.py ask "Which Brute?" --fight brute light_tank \\
      --option "As now" --option "Tougher: brute.max_health=400" --wait
  balance.py notes | reply 3 "Done, see run X" | done 3 | wait
"""
import argparse
import json
import sys
import threading
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from itertools import combinations, product
from pathlib import Path
from urllib.parse import parse_qs, urlparse

import fights
import talk

PAGE = Path(__file__).with_name('balance.html')
PORT = 8018                                     # the art workbench has 8017
SEEDS = 6
BODY_LIMIT = 1_000_000                          # bytes the page may send
CLEAR = 2                                       # errors that make a difference


# --- Text -------------------------------------------------------------------

def army_text(army):
    return ' + '.join(f'{n} {k}' for k, n in army.items())


def parse_changes(words):
    """['brute.max_health=300'] -> {'brute.max_health': 300.0}"""
    changes = {}
    for word in words or []:
        name, _, value = word.partition('=')
        try:
            if name.count('.') != 1:
                raise ValueError
            changes[name] = float(value)
        except ValueError:
            raise ValueError(f'"{word}" is not a change. Write for example '
                             f'brute.max_health=300.') from None
    return changes


def damage_rate(unit, against=None):
    """Damage per second of all its weapons, if every shot hits."""
    total = 0
    for w in unit['weapons']:
        times = w['armor_multiplier'] if against == 'armored' else 1
        total += w['damage'] * times / w['fire_interval']
    return total


def paper_power(unit):
    """sqrt(health x damage rate) per scrap, x100: strength by Lanchester's
    square law. Knows nothing of range, speed, armour, aim or splash."""
    return ((unit['max_health'] * damage_rate(unit)) ** .5
            / unit['scrap_value'] * 100)


def print_units(units):
    print(f'{"":14}{"scrap":>6}{"health":>7}{"armour":>7}{"speed":>6}'
          f'{"range":>6}{"dmg/s":>6}{"vs arm":>7}{"power":>6}')
    for key, faction in fights.factions().items():
        print(faction['title'])
        for k in faction['units']:
            u = units[k]
            reach = max((w['projectile_range'] for w in u['weapons']),
                        default=0)
            print(f'  {k:12}{u["scrap_value"]:6}{u["max_health"]:7.0f}'
                  f'{"yes" if u["armored"] else "-":>7}{u["max_speed"]:6.0f}'
                  f'{reach:6.0f}{damage_rate(u):6.0f}'
                  f'{damage_rate(u, "armored"):7.0f}{paper_power(u):6.0f}')
    print('speed px/s, range px, dmg/s if every shot hits, power = sqrt(health'
          ' x dmg/s) per scrap x100 (no range, speed or armour in it)')


def print_duel(a, b, s, units):
    error = '' if s['error'] is None else f' ± {s["error"]:.2f}'
    print(f'{army_text(a)} ({fights.scrap_of(a, units)} scrap) against '
          f'{army_text(b)} ({fights.scrap_of(b, units)} scrap)')
    print(f'  score {s["score"]:+.2f}{error}: a won {s["won_a"]} of '
          f'{s["rounds"]} rounds, in {s["seconds"]:.0f} s')
    for side, army in (('a', a), ('b', b)):
        dealt = ', '.join(f'{k} {v}' for k, v in s['dealt_' + side].items())
        print(f'  {side}: {s["alive_" + side]:.1f} of {sum(army.values())} '
              f'left; damage dealt: {dealt or "none"}')


def score_table(run):
    """{(row, column): cell}, both ways round."""
    table = {}
    for c in run['pairs']:
        table[c['a'], c['b']] = c
        table[c['b'], c['a']] = dict(c, score=-c['score'])
    return table


def order(run):
    seen = {k for c in run['pairs'] for k in (c['a'], c['b'])}
    listed = [k for f in fights.factions().values() for k in f['units']]
    return [k for k in listed if k in seen] + sorted(seen - set(listed))


def is_even(cell):
    """Whether the score may just as well be 0."""
    return abs(cell['score']) <= CLEAR * (cell['error'] or 0)


def print_matrix(run, old=None):
    table, keys = score_table(run), order(run)
    print('Score of the row against the column, equal scrap '
          f'({run["seeds"]} rounds each; ~ is even within the noise):')
    print(' ' * 13 + ''.join(f'{k[:8]:>9}' for k in keys))
    for r in keys:
        cells = [f'{"~" * is_even(cell)}{cell["score"]:+.2f}'.rjust(9)
                 if (cell := table.get((r, c))) else f'{".":>9}'
                 for c in keys]
        print(f'{r:13}' + ''.join(cells))
    for key, f in fights.factions().items():
        print(f'Mean against {f["title"]}: ' + ', '.join(
            f'{r} {sum(v) / len(v):+.2f}' for r in keys
            if (v := [table[r, c]['score'] for c in f['units']
                      if (r, c) in table])))
    if old:
        print_differences(run, old)


def differences(run, old):
    """[(a, b, before, now, clear?)], largest change first."""
    before = score_table(old)
    found = []
    for c in run['pairs']:
        o = before.get((c['a'], c['b']))
        if o:
            noise = ((c['error'] or 0) ** 2 + (o['error'] or 0) ** 2) ** .5
            found.append((c['a'], c['b'], o['score'], c['score'],
                          abs(c['score'] - o['score']) > CLEAR * noise))
    return sorted(found, key=lambda d: -abs(d[3] - d[2]))


def print_differences(run, old):
    clear = [d for d in differences(run, old) if d[4] and d[2] != d[3]]
    print(f'Clear changes since the other run: {len(clear) or "none"}')
    for a, b, was, now, _ in clear:
        print(f'  {a} against {b}: {was:+.2f} -> {now:+.2f}')


# --- Work shared by commands and page ---------------------------------------

def chosen_pairs(between, only):
    factions = fights.factions()
    if between:
        for f in between:
            if f not in factions:
                raise ValueError(f'There is no faction "{f}". Factions: '
                                 f'{", ".join(factions)}.')
        return list(product(*(factions[f]['units'] for f in between)))
    keys = [k for f in factions.values() for k in f['units']]
    unknown = set(only or []) - set(keys)
    if unknown:
        raise ValueError(f'Not in factions.toml: {", ".join(unknown)}.')
    pairs = combinations(keys, 2)
    return [p for p in pairs if not only or set(p) & set(only)]


def run_matrix(pairs, seeds, changes, slug):
    units = fights.units(changes)
    run = {'seeds': seeds, 'changes': changes, 'units': units,
           'pairs': fights.matrix(pairs, seeds, units, changes)}
    return run, fights.save_run(slug, run)


def replay_file(name):
    return talk.SCRATCH / f'{Path(name).name}.json'


def make_question(text, a, b, options, seeds):
    """Runs the fight for each option, so the owner can watch before choosing.
    options: 'Title' or 'Title: unit.number=value ...'"""
    done = []
    for option in options:
        title, _, words = option.partition(':')
        changes = parse_changes(words.split())
        units = fights.units(changes)
        armies = fights.armies(a, b, units)
        result, film = fights.duel(*armies, seeds, changes, record=True)
        done.append(({'title': title.strip(), 'changes': changes,
                      'army_a': armies[0], 'army_b': armies[1],
                      'result': result}, film))
        print(f'{title.strip()}: score {result["score"]:+.2f}')
    number = talk.add_question(text, [d[0] for d in done],
                               f'{a} against {b}')
    for i, (_, film) in enumerate(done):
        replay_file(f'q{number}-{i}').write_text(json.dumps(film))
    return number


# --- The page ---------------------------------------------------------------

class Handler(BaseHTTPRequestHandler):
    fighting = threading.Lock()                 # one fight of the page at once

    def log_message(self, *args):
        pass

    def send(self, body, kind='application/json', status=200):
        if not isinstance(body, bytes):
            body = json.dumps(body).encode()
        self.send_response(status)
        self.send_header('Content-Type', kind)
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Cache-Control', 'no-store')
        self.end_headers()
        self.wfile.write(body)

    def answer(self, action):
        # Other web sites must not reach this server through the browser.
        host = self.headers.get('Host', '').rpartition(':')[0]
        origin = self.headers.get('Origin')
        if host not in ('localhost', '127.0.0.1') or (
                origin and urlparse(origin).netloc != self.headers['Host']):
            return self.send({'error': 'Not from here.'}, status=403)
        try:
            action()
        except (ValueError, KeyError, TypeError, RuntimeError, OSError) as e:
            self.send({'error': f'{e}'}, status=400)

    def do_GET(self):
        self.answer(self.get)

    def do_POST(self):
        self.answer(self.post)

    def get(self):
        url = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(url.query).items()}
        if url.path == '/':
            self.send(PAGE.read_bytes(), 'text/html; charset=utf-8')
        elif url.path == '/setup':
            self.send({'factions': fights.factions(), 'units': fights.units(),
                       'runs': fights.saved_runs()})
        elif url.path == '/run':
            run = fights.load_run(q['name'])
            self.send(dict(run, order=order(run)))
        elif url.path == '/talk':
            self.send(dict(talk.load(), runs=fights.saved_runs()))
        elif url.path == '/replay':
            path = replay_file(q['name'])
            if not path.exists():
                raise ValueError('This fight was recorded on another machine.')
            self.send(path.read_bytes())
        else:
            self.send({'error': 'Not found.'}, status=404)

    def post(self):
        size = int(self.headers.get('Content-Length', 0))
        if size > BODY_LIMIT:
            raise ValueError('Too much data.')
        q = json.loads(self.rfile.read(size))
        if self.path == '/fight':
            changes = {k: float(v) for k, v in q['changes'].items()}
            with self.fighting:
                units = fights.units(changes)
                a, b = fights.armies(q['a'], q['b'], units)
                result, film = fights.duel(a, b, SEEDS, changes, record=True)
            return self.send({'army_a': a, 'army_b': b, 'result': result,
                              'scrap_a': fights.scrap_of(a, units),
                              'scrap_b': fights.scrap_of(b, units),
                              'film': film})
        if self.path == '/note':
            talk.add_note(q['text'], q['about'], q['changes'])
        elif self.path == '/answer':
            talk.answer(q['id'], q['choice'], q['comment'])
        elif self.path == '/done':
            talk.set_done(q['id'], q['done'])
        else:
            return self.send({'error': 'Not found.'}, status=404)
        self.send(dict(talk.load(), runs=fights.saved_runs()))


def serve(port, browser):
    server = ThreadingHTTPServer(('127.0.0.1', port), Handler)
    url = f'http://localhost:{port}/'
    print(f'{url} (Ctrl+C stops it)', flush=True)
    if browser:
        webbrowser.open(url)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


# --- Commands ---------------------------------------------------------------

def parser():
    p = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest='command', required=True, metavar='command')

    def command(name, text, tune=False):
        c = sub.add_parser(name, help=text, description=text)
        if tune:
            c.add_argument('--set', nargs='+', metavar='UNIT.NUMBER=VALUE',
                           help='numbers to try, only for this command')
            c.add_argument('--seeds', type=int, default=SEEDS,
                           help=f'rounds of each fight (default {SEEDS}; an '
                                'even number, as sides swap)')
        return c
    c = command('units', "every unit's numbers")
    c.add_argument('--set', nargs='+', metavar='UNIT.NUMBER=VALUE')
    for name, text in (('duel', 'one fight; without counts, at equal scrap'),
                       ('price', 'scrap of A that holds one scrap of B')):
        c = command(name, text, tune=True)
        c.add_argument('a', metavar='A')
        c.add_argument('b', metavar='B')
    c = command('matrix', 'every pair at equal scrap; saved in runs/',
                tune=True)
    c.add_argument('--between', nargs=2, metavar='FACTION')
    c.add_argument('--units', nargs='+', metavar='UNIT',
                   help='only pairs with these')
    c.add_argument('--save', default='matrix', metavar='NAME')
    c.add_argument('--against', metavar='RUN',
                   help='show what changed since a saved run, or "last"')
    command('goals', 'check the match-ups in factions.toml', tune=True)
    c = command('apply', 'write numbers into the .tres files')
    c.add_argument('changes', nargs='+', metavar='UNIT.NUMBER=VALUE')
    c = command('page', "the owner's page")
    c.add_argument('--port', type=int, default=PORT)
    c.add_argument('--no-browser', action='store_true')
    c = command('ask', 'ask the owner, with fights to watch')
    c.add_argument('text')
    c.add_argument('--fight', nargs=2, required=True, metavar=('A', 'B'))
    c.add_argument('--option', action='append', required=True,
                   metavar='"TITLE: UNIT.NUMBER=VALUE ..."')
    c.add_argument('--seeds', type=int, default=SEEDS)
    c.add_argument('--wait', action='store_true')
    command('wait', 'until the owner sends a note or an answer')
    command('notes', 'open notes and unanswered questions')
    c = command('reply', 'answer a note on the page')
    c.add_argument('number', type=int)
    c.add_argument('text')
    c = command('done', 'close a note')
    c.add_argument('number', type=int)
    return p


def work(o):
    changes = parse_changes(getattr(o, 'set', None))
    if getattr(o, 'seeds', SEEDS) < 1:
        raise ValueError('--seeds must be 1 or more.')
    if o.command == 'units':
        print_units(fights.units(changes))
    elif o.command == 'duel':
        units = fights.units(changes)
        a, b = fights.armies(o.a, o.b, units)
        print_duel(a, b, fights.duel(a, b, o.seeds, changes)[0], units)
    elif o.command == 'price':
        p = fights.price(o.a, o.b, o.seeds, fights.units(changes), changes)
        print(f'{o.a} against {army_text(p["army_b"])}: ' + ', '.join(
            f'{n}: {s:+.2f}' for n, s in p['points']))
        print(f'Even with {p["even_at"]} {o.a}: {p["price"]} scrap for each '
              'scrap of the enemy.' if p['price'] else
              'Never even with these numbers of units.')
    elif o.command == 'matrix':
        old = o.against and fights.load_run(
            next(iter(fights.saved_runs()), 'last') if o.against == 'last'
            else o.against)
        run, name = run_matrix(chosen_pairs(o.between, o.units), o.seeds,
                               changes, o.save)
        print_matrix(run, old)
        print(f'Saved: runs/{name}')
    elif o.command == 'goals':
        goals = fights.goals()
        cells = fights.matrix([(g['a'], g['b']) for g in goals], o.seeds,
                              fights.units(changes), changes)
        missed = 0
        for g, c in zip(goals, cells):
            good = g.get('min', -1) <= c['score'] <= g.get('max', 1)
            missed += not good
            print(f'{"ok    " if good else "MISSED"} {g["a"]} against '
                  f'{g["b"]}: {c["score"]:+.2f}, wanted {g.get("min", -1)} to '
                  f'{g.get("max", 1)}. {g["why"]}')
        return int(missed > 0)
    elif o.command == 'apply':
        changes = parse_changes(o.changes)
        fights.units(changes)                   # stops at an unknown number
        for path in fights.write_changes(changes):
            print(f'Changed {path.relative_to(fights.ROOT)}')
    elif o.command == 'page':
        serve(o.port, not o.no_browser)
    elif o.command == 'ask':
        number = make_question(o.text, *o.fight, o.option, o.seeds)
        print(f'Question {number} is on the page.', flush=True)
    elif o.command == 'notes':
        said = talk.load()
        for n in said['notes']:
            if not n['done']:
                print(talk.describe_note(n))
        for q in said['questions']:
            if not q['answered']:
                print(f'Question {q["id"]} waits for an answer: {q["text"]}')
    elif o.command == 'reply':
        talk.reply(o.number, o.text)
    elif o.command == 'done':
        talk.set_done(o.number)
    if o.command == 'wait' or getattr(o, 'wait', False):
        print('\n'.join(talk.wait()))
    return 0


def main():
    o = parser().parse_args()
    try:
        status = work(o)
    except (ValueError, RuntimeError) as e:
        sys.exit(f'balance.py: {e}')
    except KeyboardInterrupt:
        sys.exit(130)
    if o.command != 'page' and (lines := talk.news()):
        print('\nNew from the owner:\n' + '\n'.join(lines))
    sys.exit(status)


if __name__ == '__main__':
    main()
