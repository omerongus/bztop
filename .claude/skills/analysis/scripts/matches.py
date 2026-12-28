#!/usr/bin/env python3
"""Plays whole matches, AI against AI, and says how they go: how long, how
close, what is built, where it is dull, and which units get stuck.

  matches.py run                                 8 matches on every map
  matches.py run --map map_01 --seeds 20
  matches.py run --set light_tank.max_speed=260 --against last
  matches.py run --difficulty 2 --minutes 40 --save hard
  matches.py list                                earlier runs
  matches.py show last --against 20261228-1500-matches-hard
  matches.py match last 3                        one match, minute by minute

A match of 15 minutes takes about 30 s of one processor core. Both sides have
the same commander, so differences come from the map or from chance. --set
changes numbers for this run only; keys as in the skill balance.
"""
import argparse
import json
import math
import re
import statistics
import subprocess
import sys
import tempfile
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[1:1] = [str(HERE.parents[1] / 'studio/scripts'),
                 str(HERE.parents[1] / 'balance/scripts')]
import fights  # noqa: E402
import game  # noqa: E402

SEEDS = 8                                       # matches on each map
MINUTES = 30                                    # a match ends undecided then
LIMIT = 900                                     # seconds of one Godot
LEAD = .15                                      # of all army value: who leads
QUIET = 60                                      # seconds without a loss
KIND = 'matches'


# --- Playing ----------------------------------------------------------------

def maps():
    """{map_01: its name}, from world/map_catalog.gd."""
    text = (game.ROOT / 'world/map_catalog.gd').read_text()
    return {m[2]: m[1] for m in re.finditer(
        r'name = "([^"]+)".*?path = "res://world/(\w+)\.tscn"', text)}


def _play(job):
    number, plan = job
    with tempfile.NamedTemporaryFile('w', suffix='.json') as f:
        json.dump(plan, f)
        f.flush()
        done = subprocess.run(
            game.command('--fixed-fps', 60,
                         *game.script(HERE / 'match.gd', f.name)),
            env=game.environment(number), capture_output=True, text=True,
            timeout=LIMIT)
    for line in done.stdout.splitlines():
        if line.startswith('BAD '):
            raise ValueError(line[4:])
        if line.startswith('MATCH '):
            return dict(json.loads(line[6:]), map=Path(plan['scene']).stem,
                        seed=plan['seed'])
    raise RuntimeError('The match did not end well: '
                       + (done.stderr or done.stdout)[-1500:])


def play(where, seeds, changes=None, difficulty=1, minutes=MINUTES, fog=True):
    """A list of matches, `seeds` on each map."""
    game.refresh_copy()
    jobs = [{'scene': f'res://world/{name}.tscn', 'seed': seed, 'fog': fog,
             'difficulty': difficulty, 'minutes': minutes,
             'set': changes or {},
             'arena': str(HERE.parents[1] / 'balance/scripts/arena.gd')}
            for seed in range(1, seeds + 1) for name in where]
    with ThreadPoolExecutor(fights.JOBS) as pool:
        # Each gets a home of its own: they run at the same time.
        return list(pool.map(_play, enumerate(jobs)))


# --- What they say ----------------------------------------------------------

def leads(match):
    """Who leads in every sample: 1 blue, -1 red, 0 even."""
    result = []
    for s in match['samples']:
        blue, red = s['blue']['worth'], s['red']['worth']
        gap = (blue - red) / max(blue + red, 1)
        result.append(0 if abs(gap) < LEAD else int(math.copysign(1, gap)))
    return result


def measure(match):
    """The numbers of one match."""
    lead = leads(match)
    order = [x for x in lead if x]
    won = {'blue': 1, 'red': -1}.get(match['winner'], 0)
    # From when on the winner led and never lost the lead again.
    decided = next((i for i in range(len(lead) - 1, -1, -1)
                    if lead[i] != won), -1) + 1 if won else len(lead)
    times = [x[0] for x in match['losses']]
    gaps = [b - a for a, b in zip(times, times[1:] + [match['seconds']])]
    last = match['samples'][-1]
    return {
        'minutes': match['seconds'] / 60,
        'first loss': times[0] / 60 if times else match['seconds'] / 60,
        'lead changes': sum(a != b for a, b in zip(order, order[1:])),
        'decided at': decided / max(len(lead), 1),
        'comeback': float(bool(won) and -won in lead[len(lead) // 2:]),
        'losses per minute': len(times) / max(match['seconds'] / 60, .1),
        'quiet share': sum(g for g in gaps if g > QUIET) / match['seconds'],
        'longest quiet': max(gaps, default=match['seconds']) / 60,
        'scrap left on map': last['on_map'],
        'scrap in the bank': (last['blue']['bank'] + last['red']['bank']) / 2,
        'stuck units': len(match['stuck'])}


def chance(wins, games):
    """How often a fair coin is at least this one-sided."""
    if not games:
        return 1.0
    far = abs(wins - games / 2)
    return sum(math.comb(games, k) for k in range(games + 1)
               if abs(k - games / 2) >= far - 1e-9) / 2 ** games


def mix(matches):
    """[(unit, built per match, share of them lost)], most built first."""
    built, lost = Counter(), Counter()
    for m in matches:
        for side in ('blue', 'red'):
            built.update(m['built'][side])
            lost.update(m['lost'][side])
    return [(name, n / len(matches), min(lost[name] / n, 1))
            for name, n in built.most_common()]


def never_built(matches):
    """What the build menus offer and nobody made."""
    seen = {name for name, _, _ in mix(matches)}
    offered = {}
    for path in (game.ROOT / 'data/buildables').glob('*.tres'):
        if m := re.search(r'^display_name = "(.*)"', path.read_text(), re.M):
            offered[m[1]] = path.stem
    return sorted(set(offered) - seen)


def summary(matches):
    """{wins, games, undecided, numbers: {name: [median, low, high]}}"""
    all_ = [measure(m) for m in matches]
    decided = [m for m in matches if m['winner']]
    return {'games': len(matches), 'undecided': len(matches) - len(decided),
            'blue wins': sum(m['winner'] == 'blue' for m in decided),
            'numbers': {k: [statistics.median(v := [a[k] for a in all_]),
                            min(v), max(v)] for k in all_[0]}}


# --- Telling ----------------------------------------------------------------

HELP = {
    'decided at': 'of the match: after it the winner always led',
    'comeback': 'share of matches won by who was behind after half of it',
    'quiet share': f'of the time in stretches over {QUIET} s without a loss'}
SHARES = ('decided at', 'quiet share')


def _number(name, value):
    return f'{value:.0%}' if name in (*SHARES, 'comeback') else f'{value:.1f}'


def describe(run, old=None):
    lines = []
    if run['changes']:
        lines.append('Tried: ' + ', '.join(
            f'{k}={v:g}' for k, v in run['changes'].items()))
    for name in sorted({m['map'] for m in run['matches']}):
        mine = [m for m in run['matches'] if m['map'] == name]
        before = [m for m in (old or {}).get('matches', [])
                  if m['map'] == name]
        s, o = summary(mine), summary(before) if before else None
        decided = s['games'] - s['undecided']
        p = chance(s['blue wins'], decided)
        lines += ['', f'{name} ({maps().get(name, "?")}): {s["games"]} '
                  f'matches, {s["undecided"]} without a winner',
                  f'  Blue won {s["blue wins"]} of {decided}'
                  + (' (may be only chance)' if p > .05 else
                     f' (the map favours a side: chance {p:.1%})')]
        for key, (mid, low, high) in s['numbers'].items():
            if key == 'comeback':
                mid = statistics.mean(measure(m)[key] for m in mine)
                spread = ''
            else:
                spread = f'{_number(key, low)} to {_number(key, high)}'
            was = ''
            if o:
                old_mid = o['numbers'][key][0] if key != 'comeback' else \
                    statistics.mean(measure(m)[key] for m in before)
                was = f'  before {_number(key, old_mid)}'
            lines.append(f'  {key:20}{_number(key, mid):>7}  {spread:16}{was}'
                         f'  {HELP.get(key, "")}'.rstrip())
    lines += ['', 'Built per match (share lost)']
    old_mix = {n: b for n, b, _ in mix(old['matches'])} if old else {}
    for name, built, lost in mix(run['matches']):
        was = f'  before {old_mix.get(name, 0):.1f}' if old else ''
        lines.append(f'  {name:20}{built:7.1f}  {lost:4.0%}{was}')
    if absent := never_built(run['matches']):
        lines.append(f'  Never built: {", ".join(absent)}')
    stuck = [(m, x) for m in run['matches'] for x in m['stuck']]
    if stuck:
        lines += ['', f'Stood still with work to do ({len(stuck)}); see it '
                  'with playtest.py']
        for m, (t, side, unit, x, y, doing) in stuck[:12]:
            lines.append(f'  {m["map"]} seed {m["seed"]} at {t:.0f} s: {side} '
                         f'{unit} at ({x}, {y}), {doing}')
    return '\n'.join(lines).strip()


def tell(match):
    """One match, minute by minute."""
    lines = [f'{match["map"]} seed {match["seed"]}: {match["winner"] or "no"}'
             f' winner after {match["seconds"] / 60:.1f} min', '',
             'min   army blue/red    bank blue/red   on map  lost blue/red']
    for minute in range(int(match['seconds'] / 60) + 1):
        now = [s for s in match['samples'] if s['time'] < (minute + 1) * 60]
        if not now:
            continue
        s = now[-1]
        gone = Counter(x[1] for x in match['losses']
                       if minute <= x[0] / 60 < minute + 1)
        lines.append(
            f'{minute:3} {s["blue"]["worth"]:7}/{s["red"]["worth"]:<7}'
            f'{s["blue"]["bank"]:8}/{s["red"]["bank"]:<7}{s["on_map"]:7}'
            f'{gone["blue"]:7}/{gone["red"]}')
    return '\n'.join(lines)


# --- Saved runs and commands ------------------------------------------------

def saved():
    return sorted((p.parent.name for p in
                   fights.RUNS.glob(f'*-{KIND}-*/result.json')), reverse=True)


def load(name):
    names = saved()
    if name == 'last' and names:
        name = names[0]
    if name not in names:
        raise ValueError(f'There is no run "{name}". Runs: '
                         f'{", ".join(names) or "none yet"}.')
    return json.loads((fights.RUNS / name / 'result.json').read_text())


def _changes(texts):
    result = {}
    for text in texts:
        m = re.fullmatch(r'(\w+\.\w+)=(-?[\d.]+)', text)
        if not m:
            raise ValueError(f'"{text}" is not UNIT.NUMBER=VALUE.')
        result[m[1]] = float(m[2])
    return result


def parser():
    p = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest='command', required=True, metavar='command')
    c = sub.add_parser('run', help='play matches')
    c.add_argument('--map', action='append', default=[],
                   help='default: every map of the catalog')
    c.add_argument('--seeds', type=int, default=SEEDS,
                   help=f'matches on each map (default: {SEEDS})')
    c.add_argument('--difficulty', type=int, default=1, choices=(0, 1, 2))
    c.add_argument('--minutes', type=float, default=MINUTES)
    c.add_argument('--no-fog', action='store_true')
    c.add_argument('--set', nargs='+', default=[], metavar='UNIT.NUMBER=VALUE')
    c.add_argument('--save', default='run', metavar='NAME')
    c.add_argument('--against', metavar='RUN')
    sub.add_parser('list', help='earlier runs')
    c = sub.add_parser('show', help='a run again')
    c.add_argument('run')
    c.add_argument('--against', metavar='RUN')
    c = sub.add_parser('match', help='one match, minute by minute')
    c.add_argument('run')
    c.add_argument('number', type=int, help='from 1')
    return p


def work(o):
    old = load(o.against) if getattr(o, 'against', None) else None
    if o.command == 'run':
        known = maps()
        for name in o.map:
            if name not in known:
                raise ValueError(f'There is no map "{name}". Maps: '
                                 f'{", ".join(known)}.')
        changes = _changes(o.set)
        run = {'changes': changes, 'difficulty': o.difficulty,
               'matches': play(o.map or list(known), o.seeds, changes,
                               o.difficulty, o.minutes, not o.no_fog)}
        name = fights.save_run(o.save, run, KIND)
        print(describe(run, old))
        print(f'\nSaved: runs/{name}')
    elif o.command == 'show':
        print(describe(load(o.run), old))
    elif o.command == 'match':
        matches = load(o.run)['matches']
        if not 0 < o.number <= len(matches):
            raise ValueError(f'The run has {len(matches)} matches.')
        print(tell(matches[o.number - 1]))
    else:
        print('\n'.join(saved()) or 'none yet')


def main():
    try:
        work(parser().parse_args())
    except (ValueError, RuntimeError, OSError) as e:
        sys.exit(f'matches.py: {e}')


if __name__ == '__main__':
    main()
