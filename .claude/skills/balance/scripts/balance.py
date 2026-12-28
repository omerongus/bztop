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
  balance.py mix brood core_guard          mixed armies of two factions
  balance.py duel brood:pack core_guard:combined       two of those
  balance.py goals                         match-ups the owner decided
  balance.py apply brute.max_health=300    write numbers into the .tres files
  balance.py ask "Which Brute?" --fight brute light_tank \\
      --option "As now" --option "Tougher: brute.max_health=400"
The owner's page is the Balance module of the studio:
  python3 .claude/skills/studio/scripts/studio.py page
"""
import argparse
import json
import os
import sys
import uuid
from itertools import combinations, product
from pathlib import Path

sys.path.append(str(Path(__file__).resolve().parents[2] / 'studio/scripts'))
import fights  # noqa: E402
import places  # noqa: E402
import talk  # noqa: E402

SEEDS = 6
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


def mean_score(cells):
    return sum(c['score'] for c in cells) / len(cells)


def print_mixes(cells):
    for c in cells:
        print(f'{c["a"]:9} against {c["b"]:9} {c["score"]:+.2f} '
              f'± {c["error"] or 0:.2f}  after {c["seconds"]:3.0f} s, left '
              f'{c["alive_a"]:.1f} of {sum(c["army_a"].values())} and '
              f'{c["alive_b"]:.1f} of {sum(c["army_b"].values())}   '
              f'({army_text(c["army_a"])} / {army_text(c["army_b"])})')
    print(f'Mean {mean_score(cells):+.2f}')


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
    return places.LOCAL / f'replays/{Path(name).name}.json'


def make_question(text, a, b, options, seeds):
    """Runs the fight for each option, so the owner can watch before choosing.
    options: 'Title', 'Title: unit.number=value ...' or
    'Title | what it means: unit.number=value ...'"""
    done = []
    for option in options:
        title, _, words = option.partition(':')
        title, _, meaning = title.partition('|')
        changes = parse_changes(words.split())
        units = fights.units(changes)
        armies = fights.armies(a, b, units)
        result, film = fights.duel(*armies, seeds, changes, record=True)
        name = f'{uuid.uuid4().hex[:12]}'
        replay_file(name).parent.mkdir(parents=True, exist_ok=True)
        replay_file(name).write_text(json.dumps(film))
        sides = [army_text(army) for army in armies]
        done.append({
            'title': title.strip(),
            'detail': f'{meaning.strip() or words.strip() or "No change"}. '
                      f'{sides[0]} against {sides[1]}: score '
                      f'{result["score"]:+.2f}, left {result["alive_a"]:.1f} '
                      f'and {result["alive_b"]:.1f}.',
            'show': {'a': sides[0], 'b': sides[1], 'changes': changes,
                     'replay': name, 'title': title.strip()}})
        print(f'{title.strip()}: score {result["score"]:+.2f}')
    return talk.add_question(os.environ.get('STUDIO_AGENT', 'terminal'), text,
                             done, 'balance')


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
    c = command('mix', 'mixed armies of two factions, equal scrap', tune=True)
    c.add_argument('a', metavar='FACTION')
    c.add_argument('b', metavar='FACTION')
    command('goals', 'check the match-ups in factions.toml', tune=True)
    c = command('apply', 'write numbers into the .tres files')
    c.add_argument('changes', nargs='+', metavar='UNIT.NUMBER=VALUE')
    c = command('ask', 'ask the owner, with fights to watch')
    c.add_argument('text')
    c.add_argument('--fight', nargs=2, required=True, metavar=('A', 'B'))
    c.add_argument('--option', action='append', required=True,
                   metavar='"TITLE | MEANING: UNIT.NUMBER=VALUE ..."')
    c.add_argument('--seeds', type=int, default=SEEDS)
    c.add_argument('--wait', action='store_true')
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
    elif o.command == 'mix':
        print_mixes(fights.mixes(o.a, o.b, o.seeds, fights.units(changes),
                                 changes))
    elif o.command == 'goals':
        goals = fights.goals()
        units, factions = fights.units(changes), fights.factions()
        cells = []
        for g in goals:
            if g['a'] in factions:
                fought = fights.mixes(g['a'], g['b'], o.seeds, units, changes)
                cells.append({'score': mean_score(fought)})
            else:
                cells += fights.matrix([(g['a'], g['b'])], o.seeds, units,
                                       changes)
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
    elif o.command == 'ask':
        number = make_question(o.text, *o.fight, o.option, o.seeds)
        print(f'Question {number} is on the page.', flush=True)
        if o.wait:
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
    sys.exit(status)


if __name__ == '__main__':
    main()
