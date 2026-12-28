"""Runs fights between armies in the real game, headless and in parallel.

The game runs from a copy of the working tree in ~/.cache, so neither the
import nor a running editor touch the project. Numbers can be changed for a
run only ("brute.max_health": 300); no file of the game is edited.
"""
import fcntl
import hashlib
import json
import math
import os
import re
import shutil
import statistics
import subprocess
import tempfile
import time
import tomllib
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]                          # the game's repository
FACTIONS = HERE.parent / 'factions.toml'
RUNS = ROOT / 'runs'
CACHE = (Path(os.environ.get('XDG_CACHE_HOME', Path.home() / '.cache'))
         / 'bztop-balance'
         / hashlib.sha1(str(ROOT).encode()).hexdigest()[:8])
GODOT = os.environ.get('GODOT', 'godot')
JOBS = int(os.environ.get('JOBS', max(1, min(10, (os.cpu_count() or 2) - 2))))
PROCESS_LIMIT = 900                             # seconds one Godot may take
SCRAP = 360                                     # least scrap per side, equal
MOST_SCRAP = 900                                # most, to get both sides even
EVEN = .02                                      # scrap difference that is fine
MOST_UNITS = 45                                 # largest army of a price scan
PRICE_STEPS = (.35, .5, .7, 1, 1.4, 2, 2.8, 4)  # times the enemy's scrap
FIRST_SEED = 1000


# --- The game's copy --------------------------------------------------------

def git(*args):
    r = subprocess.run(['git', '-C', str(ROOT), *args], capture_output=True,
                       text=True)
    if r.returncode:
        raise ValueError(f'git {args[0]}: {r.stderr.strip()}')
    return r.stdout


def godot(name, *args):
    """A headless Godot with a home of its own, as a subprocess."""
    home = CACHE / f'home_{name}'
    home.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, HOME=str(home), XDG_DATA_HOME=str(home),
               XDG_CONFIG_HOME=str(home), XDG_CACHE_HOME=str(home))
    return subprocess.run(
        [GODOT, '--headless', '--path', str(CACHE / 'game'), *map(str, args)],
        env=env, capture_output=True, text=True, timeout=PROCESS_LIMIT)


def refresh_copy():
    """Bring the copy up to date with the working tree."""
    copy = CACHE / 'game'
    copy.mkdir(parents=True, exist_ok=True)
    with open(CACHE / 'lock', 'w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        skip = ('.claude/', 'scratch/', 'runs/', 'kb/', 'docs/', 'tests/')
        names = {n for n in git('ls-files', '-co', '--exclude-standard',
                                '-z').split('\0')
                 if n and not n.startswith(skip) and (ROOT / n).is_file()}
        listing = CACHE / 'files.json'
        old = json.loads(listing.read_text()) if listing.exists() else {}
        new = {}
        for n in names:
            stat = (ROOT / n).stat()
            new[n] = [stat.st_mtime_ns, stat.st_size]
        if new == old:
            return
        listing.unlink(missing_ok=True)         # half a copy is no copy
        for n in old.keys() - names:
            (copy / n).unlink(missing_ok=True)
        for n in names:
            if new[n] != old.get(n):
                (copy / n).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / n, copy / n)
        # The editor plugin is of no use here.
        project = copy / 'project.godot'
        project.write_text(''.join(
            line for line in project.read_text().splitlines(True)
            if 'res://addons/godot_ai/plugin.cfg' not in line))
        done = godot('import', '--import')
        if done.returncode:
            raise RuntimeError(f'Godot could not import the game:\n'
                               f'{(done.stdout + done.stderr)[-2000:]}')
        listing.write_text(json.dumps(new))


# --- Running fights ---------------------------------------------------------

def _process(number, plan):
    """One Godot: (the units if asked for, the fights it took)."""
    with tempfile.NamedTemporaryFile('w', suffix='.json') as f:
        json.dump(plan, f)
        f.flush()
        done = godot(number, '--fixed-fps', 60, '--script',
                     HERE / 'launch.gd', '--', f.name)
    units, fights = None, []
    for line in done.stdout.splitlines():
        kind, _, rest = line.partition(' ')
        if kind == 'BAD':
            raise ValueError(rest)
        if kind == 'UNITS':
            units = json.loads(rest)
        if kind == 'FIGHT':
            fights.append(json.loads(rest))
    broken = re.findall(r'^(?:SCRIPT ERROR|Parse Error).*', done.stderr, re.M)
    if broken or done.returncode:
        raise RuntimeError(f'Godot failed (exit code {done.returncode}): '
                           f'{broken[:3] or done.stderr[-1500:]}')
    return units, fights


def units(changes=None):
    """{key: its numbers, "weapons": [...]} of every unit in factions.toml."""
    keys = [k for f in factions().values() for k in f['units']]
    refresh_copy()
    return _process('units', {'set': changes or {}, 'dump': True, 'keys': keys,
                              'fights': []})[0]


def run(fights, changes=None):
    """Runs the fights ({a, b, seed, swap, record}); results in their order."""
    refresh_copy()
    fights = [dict(f, id=i) for i, f in enumerate(fights)]

    def size(fight):
        return sum(fight['a'].values()) + sum(fight['b'].values())
    n = min(JOBS, len(fights))
    with (tempfile.TemporaryDirectory() as claims,
          ThreadPoolExecutor(n) as pool):
        plan = {'set': changes or {}, 'dump': False, 'claims': claims,
                'fights': sorted(fights, key=size, reverse=True)}
        done = [f for _, part in pool.map(_process, range(n), [plan] * n)
                for f in part]
    if len(done) != len(fights):
        raise RuntimeError(f'Only {len(done)} of {len(fights)} fights ended.')
    return sorted(done, key=lambda f: f['id'])


# --- Armies -----------------------------------------------------------------

def factions():
    data = tomllib.loads(FACTIONS.read_text())
    return {k: v for k, v in data.items() if k != 'goal'}


def goals():
    return tomllib.loads(FACTIONS.read_text()).get('goal', [])


def parse_army(text, known):
    """'3 heavy_tank + 2 scout' -> {key: count}; None for a count left out."""
    army = {}
    for part in text.split('+'):
        m = re.fullmatch(r'\s*(\d+)?\s*(\w+)\s*', part)
        if not m or m[2] not in known or m[1] == '0':
            raise ValueError(f'"{part.strip()}" is not an army. Write for '
                             f'example "3 {next(iter(known))}". Units: '
                             f'{", ".join(known)}.')
        army[m[2]] = int(m[1]) if m[1] else None
    if None in army.values() and len(army) > 1:
        raise ValueError('A mixed army needs a number for each unit.')
    return army


def scrap_of(army, known):
    return sum(n * known[k]['scrap_value'] for k, n in army.items())


def even_counts(cost_a, cost_b, least=SCRAP, most=MOST_SCRAP):
    """How many of each make two armies of the same scrap.

    The smallest armies of at least `least` scrap that differ by EVEN or less;
    if there are none up to `most`, those that differ least. Rounding each side
    alone would give one side up to 20 % more scrap.
    """
    best = None
    for a in range(1, most // cost_a + 1):
        b = max(1, round(a * cost_a / cost_b))
        low, high = sorted((a * cost_a, b * cost_b))
        if low < least or high > most * 1.1:
            continue
        off = (high - low) / low
        if off <= EVEN:
            return a, b
        if best is None or off < best[0]:
            best = off, a, b
    if best is None:                            # very expensive units
        return max(1, round(cost_b / cost_a)), max(1, round(cost_a / cost_b))
    return best[1:]


def armies(a, b, known):
    """Fills in the counts left out, so both sides have the same scrap."""
    a, b = parse_army(a, known), parse_army(b, known)
    ka, kb = next(iter(a)), next(iter(b))
    ca, cb = known[ka]['scrap_value'], known[kb]['scrap_value']
    if a[ka] is None and b[kb] is None:
        a[ka], b[kb] = even_counts(ca, cb)
    elif a[ka] is None:
        a[ka] = max(1, round(scrap_of(b, known) / ca))
    elif b[kb] is None:
        b[kb] = max(1, round(scrap_of(a, known) / cb))
    return a, b


# --- Measurements -----------------------------------------------------------

def rounds(a, b, seeds, record=False):
    """The same fight with several seeds, sides swapped every other time."""
    return [{'a': a, 'b': b, 'seed': FIRST_SEED + s // 2, 'swap': bool(s % 2),
             'record': record and s == 0} for s in range(seeds)]


def summary(results):
    """Several rounds in one: mean score of a (-1 to 1), its error, times."""
    scores = [r['left_a'] - r['left_b'] for r in results]
    n = len(results)

    def mean(name):
        return round(statistics.fmean(r[name] for r in results), 3)

    def dealt(side):
        total = defaultdict(float)
        for r in results:
            for k, v in r['dealt_' + side].items():
                total[k] += v / n
        return {k: round(v) for k, v in total.items()}
    return {'score': round(statistics.fmean(scores), 3),
            'error': round(statistics.stdev(scores) / math.sqrt(n), 3)
            if n > 1 else None,
            'rounds': n, 'won_a': sum(s > 0 for s in scores),
            'seconds': mean('seconds'), 'first_hit': mean('first_hit'),
            'alive_a': mean('alive_a'), 'alive_b': mean('alive_b'),
            'dealt_a': dealt('a'), 'dealt_b': dealt('b')}


def duel(a, b, seeds, changes=None, record=False):
    """(summary, recorded fight or None) of army a against army b."""
    results = run(rounds(a, b, seeds, record), changes)
    return summary(results), results[0] if record else None


def matrix(pairs, seeds, known, changes=None):
    """[{a, b, army_a, army_b, ...summary}] of every pair at equal scrap."""
    jobs, sides = [], []
    for a, b in pairs:
        sides.append(armies(a, b, known))
        jobs += rounds(*sides[-1], seeds)
    results = run(jobs, changes)
    return [{'a': a, 'b': b, 'army_a': sides[i][0], 'army_b': sides[i][1],
             **summary(results[i * seeds:(i + 1) * seeds])}
            for i, (a, b) in enumerate(pairs)]


def price(a, b, seeds, known, changes=None):
    """How much scrap of a holds one scrap of b, and the scores behind it.

    Army b stays the same and army a grows. The answer is where the score
    crosses 0; None if it never does.
    """
    _, army_b = armies(a, b, known)
    worth = scrap_of(army_b, known)
    cost = known[a]['scrap_value']
    counts = sorted({n for step in PRICE_STEPS
                     if 1 <= (n := round(step * worth / cost)) <= MOST_UNITS})
    jobs = [r for n in counts for r in rounds({a: n}, army_b, seeds)]
    results = run(jobs, changes)
    points = [(n, summary(results[i * seeds:(i + 1) * seeds])['score'])
              for i, n in enumerate(counts)]
    return {'a': a, 'army_b': army_b, 'points': points,
            'even_at': (even := crossing(points)),
            'price': even and round(even * cost / worth, 2)}


def crossing(points):
    """Where the score goes from below 0 to above it, between two armies."""
    for (n0, s0), (n1, s1) in zip(points, points[1:]):
        if s0 <= 0 < s1:
            return round(n0 + (n1 - n0) * -s0 / (s1 - s0), 1)
    return None


# --- Saved runs -------------------------------------------------------------

def save_run(slug, data):
    """runs/<date>-balance-<slug>/result.json, with what it was run on."""
    base = f'{time.strftime("%Y%m%d-%H%M")}-balance-{slug}'
    folder, n = RUNS / base, 2
    while folder.exists():
        folder, n = RUNS / f'{base}-{n}', n + 1
    folder.mkdir(parents=True)
    diff = git('diff', 'HEAD', '--', '*.tres', '*.gd', '*.tscn')
    if diff:
        (folder / 'changes.diff').write_text(diff)
    data = {'commit': git('rev-parse', '--short', 'HEAD').strip(),
            'dirty': bool(diff), 'godot': godot_version(), **data}
    (folder / 'result.json').write_text(json.dumps(data, indent=1) + '\n')
    return folder.name


def godot_version():
    return subprocess.run([GODOT, '--version'], capture_output=True,
                          text=True).stdout.strip()


def saved_runs():
    """Names of the saved matrices, newest first."""
    return sorted((p.parent.name for p in RUNS.glob('*-balance-*/result.json')),
                  reverse=True)


def load_run(name):
    if name not in saved_runs():
        raise ValueError(f'There is no run "{name}". Runs: '
                         f'{", ".join(saved_runs()) or "none yet"}.')
    return json.loads((RUNS / name / 'result.json').read_text())


# --- Writing numbers into the game ------------------------------------------

def write_changes(changes, root=ROOT):
    """Puts tried numbers into the .tres files. A new unit cost also goes to
    its build menu entry. Returns the files changed."""
    texts = {}
    for change, value in changes.items():
        key, name = change.split('.')
        files = [p for p in (root / f'data/units/{key}.tres',
                             root / f'weapons/data/{key}.tres',
                             root / f'data/ai/{key}.tres') if p.exists()][:1]
        if not files:
            raise ValueError(f'There is no .tres file for "{key}".')
        lines = [(files[0], name)]
        menu = root / f'data/buildables/{key}.tres'
        if name == 'scrap_value' and menu.exists():
            lines.append((menu, 'cost'))
        for path, field in lines:
            text = texts.get(path) or path.read_text()
            old = re.search(rf'^{field} = (.*)$', text, re.M)
            line = f'{field} = {written(value, old and old[1])}'
            texts[path] = (text[:old.start()] + line + text[old.end():] if old
                           else text.rstrip('\n') + f'\n{line}\n')
    for path, text in texts.items():
        path.write_text(text)
    return list(texts)


def written(value, old):
    """A number the way the file has it: 300.0, or 90 where it was whole."""
    if old in ('true', 'false'):
        return 'true' if value else 'false'
    whole = old is not None and re.fullmatch(r'-?\d+', old)
    return str(round(value)) if whole else str(float(value))


@contextmanager
def locked(path):
    """Holds a file lock, so the page and a command never write at once."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, 'w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        yield
