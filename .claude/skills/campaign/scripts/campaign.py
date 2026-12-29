#!/usr/bin/env python3
"""Reads the campaign as a player lives it, says what looks wrong, and lets a
bot play the missions.

  campaign.py show                      all missions: story, threat, what is new
  campaign.py show 2                    one mission, step by step
  campaign.py story                     only what the player reads, in order
  campaign.py check                     warnings about text, pace and order
  campaign.py play                      the bot plays every mission 5 times
  campaign.py play 2 3 --seeds 10 --save waves
  campaign.py result last --against 20261228-1500-campaign-waves
  campaign.py list                      earlier runs

A mission is its number, or the name of its file in campaign/missions/ if the
catalogue does not list it yet. A mission of 5 minutes takes about 6 s.
"""
import argparse
import json
import re
import statistics
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[1:1] = [str(HERE.parents[1] / 'studio/scripts'),
                 str(HERE.parents[1] / 'balance/scripts')]
import fights  # noqa: E402
import game  # noqa: E402

SEEDS = 5
MINUTES = 30                                    # the bot gives up then
SPEED = 10                                      # times real time, at most
LIMIT = 300                                     # seconds of one Godot
KIND = 'campaign'
# Assumed, not measured: people read about 4 words a second, and in a fight
# half of that.
WORDS_PER_SECOND = 2.5
MANY_WORDS = 35                                 # in one radio message
SIDE_WORDS = 12                                 # of a side goal: a small line
MANY_NEW = 5                                    # new things in one mission
WAITS = ('read', 'survive')                     # goals that only take time
SAFE_BASE, SAFE_TANK = .9, .5                   # health never under it
SHARE = .5                                      # of a mission in one step
SPEAKER = re.compile(r'\b([A-Z][A-Z]+):\s*')


class Trouble(ValueError):
    """Something the user can solve."""


# --- Reading ----------------------------------------------------------------

def godot(number, script, *args, limit=LIMIT):
    """The JSON that a script of this folder prints after its mark."""
    done = subprocess.run(
        game.command('--fixed-fps', 60, *game.script(HERE / script, *args)),
        env=game.environment(number), capture_output=True, text=True,
        timeout=limit)
    for line in done.stdout.splitlines():
        if line.startswith(('CAMPAIGN ', 'MISSION ')):
            return json.loads(line.split(' ', 1)[1]), done.stderr
    raise RuntimeError(f'{script} did not end well: '
                       + (done.stderr or done.stdout)[-1500:])


def read():
    """The campaign as the game reads it, see describe.gd."""
    game.refresh_copy()
    return godot(0, 'describe.gd')[0]


def pick(data, names):
    """The missions with these numbers or file names; all if there are none."""
    known = data['missions']
    found = []
    for name in names:
        one = [m for i, m in enumerate(known, 1)
               if name in (str(i), m['file'])]
        if not one:
            raise Trouble(f'There is no mission "{name}". Missions: ' + ', '
                          .join(f'{i} {m["file"]}'
                                for i, m in enumerate(known, 1)))
        found += one
    return found or known


def words(text):
    return len(SPEAKER.sub('', text).split())


def seconds_to_read(text):
    return words(text) / WORDS_PER_SECOND


def wave(step, data):
    """The enemies a step sends: [keys]."""
    if step['action'] != 'spawn_wave':
        return []
    return [k.strip() for k in step['action_arg'].split(',') if k.strip()]


def threat(step, data):
    """What the wave of a step is worth in scrap."""
    return sum(data['enemies'][k]['worth'] for k in wave(step, data))


def beside(mission):
    """[(when, text)]: what the player reads of side goals and radio lines."""
    found = []
    for g in mission['side_goals']:
        found.append((f'Optional, from step {g["from_step"]}', g['text']))
        if g['done_line']:
            found.append(('When it is done', g['done_line']))
    for x in mission['radio_lines']:
        when = f'{x["after"]:g} s after step {x["step"]} began'
        if x['marker']:
            when = f'Near {x["marker"]}, from {when}'
        found.append((when, x['text']))
    return found


def speakers(mission):
    """{name: how many times it speaks} in a mission."""
    said = [s['text'] for s in mission['steps']] + [mission['outro']] \
        + [text for _, text in beside(mission)] \
        + list(mission['losses'].values()) + list(mission['kills'].values())
    count = {}
    for name in SPEAKER.findall('\n'.join(said)):
        count[name] = count.get(name, 0) + 1
    return count


def contents(mission, data):
    """What the player meets in a mission: {kind of thing: name}."""
    steps, side = mission['steps'], mission['side_goals']
    acts = steps + side + [g['reward'] for g in side if g['reward']]
    names = {e['name'] for e in data['enemies'].values()}
    foes = {data['enemies'][k]['name'] for s in acts for k in wave(s, data)}
    foes |= {s['goal_arg'] for s in steps + side if s['goal_arg'] in names}
    foes |= names & set(mission['kills'])
    may = set()
    for s in steps:
        may |= set(data['builds']) if s['build'] == 'all' else {
            b for b in s['build'].split('|') if b in data['builds']}
    if not steps or not steps[0]['build']:      # no limit from the start
        may = set(data['builds'])
    return {'enemy': foes, 'build': may,
            'goal': {s['goal'] for s in steps + side} - set(WAITS),
            'event': {s['action'] for s in acts} - {''}}


def news(data):
    """For every mission what was in none before: [[(kind, name)]]."""
    seen, result = set(), []
    for mission in data['missions']:
        now = {(kind, name) for kind, all_ in contents(mission, data).items()
               for name in all_}
        result.append(sorted(now - seen))
        seen |= now
    return result


# --- What looks wrong -------------------------------------------------------

def may_build(steps, i):
    """What the player may build in step i, from 1: 'all', 'Scout|Factory'."""
    return next((s['build'] for s in reversed(steps[:i]) if s['build']),
                'all')


def beside_warnings(mission):
    """[text] about the side goals and radio lines of a mission."""
    found, steps = [], mission['steps']
    for g in mission['side_goals']:
        name = f'side goal "{g["text"]}"'
        if words(g['text']) > SIDE_WORDS:
            found.append(f'{name}: {words(g["text"])} words, it is shown '
                         'small')
        if not g['done_line']:
            found.append(f'{name}: nobody says anything when it is done')
        wanted = set(g['goal_arg'].split('|'))
        later = [may_build(steps, i)
                 for i in range(g['from_step'], len(steps) + 1)]
        if g['goal'] in ('own', 'own_any') and later and not any(
                may == 'all' or wanted & set(may.split('|'))
                for may in later):
            found.append(f'{name}: the player may never build '
                         f'{" or ".join(sorted(wanted))}')
    for when, text in beside(mission):
        if words(text) > MANY_WORDS:
            found.append(f'{words(text)} words in one message ({when})')
    return found


def warnings(data):
    """[(mission number, step number or 0, text)]."""
    found = []
    fresh = news(data)
    for n, mission in enumerate(data['missions'], 1):
        def say(step, text, n=n):
            found.append((n, step, text))
        steps = mission['steps']
        for i, s in enumerate(steps, 1):
            need = round(seconds_to_read(s['text']))
            if s['goal'] in WAITS and s['goal_count'] < need:
                say(i, f'{words(s["text"])} words in {s["goal_count"]} s: '
                       f'reading them takes about {need} s')
            elif words(s['text']) > MANY_WORDS:
                say(i, f'{words(s["text"])} words in one message')
            may = may_build(steps, i)
            wanted = s['goal_arg'].split('|')
            if s['goal'] in ('own', 'own_any') and may != 'all' \
                    and not set(wanted) & set(may.split('|')):
                say(i, f'it asks for {" or ".join(wanted)}, but the player '
                       f'may only build {may}')
        for i in range(len(steps) - 2):
            if all(s['goal'] in WAITS and not s['action']
                   for s in steps[i:i + 3]):
                say(i + 1, 'three steps in a row with nothing to do')
                break
        for text in beside_warnings(mission):
            say(0, text)
        # The first mission is new in everything.
        learned = [x for x in fresh[n - 1] if x[0] != 'build']
        if n > 1 and not fresh[n - 1]:
            say(0, 'nothing in it is new')
        if n > 1 and len(learned) > MANY_NEW:
            say(0, f'{len(learned)} new things at once: '
                + ', '.join(name for _, name in learned))
        if not mission['outro']:
            say(0, 'it has no last line (outro)')
        if not mission['losses']:
            say(0, 'nobody says anything when the player loses something')
        if not mission['listed']:
            say(0, 'it is not in CampaignCatalog.MISSIONS yet')
    return found


# --- Playing ----------------------------------------------------------------

def _play(job):
    number, mission, seed = job
    with tempfile.NamedTemporaryFile('w', suffix='.json') as f:
        json.dump({'mission': mission['path'], 'seed': seed, 'speed': SPEED,
                   'minutes': MINUTES}, f)
        f.flush()
        result, errors = godot(number, 'bot.gd', f.name)
    broken = sorted({x.strip() for x in errors.splitlines()
                     if x.startswith('SCRIPT ERROR')})
    return dict(result, file=mission['file'], title=mission['title'],
                seed=seed, errors=broken,
                asked=[{k: s[k] for k in ('goal', 'goal_arg', 'text')}
                       for s in mission['steps']])


def play(missions, seeds=SEEDS):
    """[one play of the bot], `seeds` of every mission."""
    jobs = [(i, m, seed) for i, (seed, m) in enumerate(
        (seed, m) for seed in range(1, seeds + 1) for m in missions)]
    with ThreadPoolExecutor(fights.JOBS) as pool:
        # Each gets a home of its own: they run at the same time.
        return list(pool.map(_play, jobs))


def step_times(one):
    """Seconds spent in every step that was reached."""
    began = [s['began'] for s in one['steps']] + [one['seconds']]
    return [b - a for a, b in zip(began, began[1:])][:len(one['asked'])]


def quiet(one):
    """The longest time (s) in which nothing died on either side."""
    times = sorted([0, *(x[0] for x in one['kills'] + one['losses']),
                    one['seconds']])
    return max(b - a for a, b in zip(times, times[1:]))


def measure(one):
    base = [s['base'] for s in one['samples'] if s['base'] is not None]
    return {'minutes': one['seconds'] / 60,
            'lost, in scrap': sum(x[2] for x in one['losses']),
            'killed, in scrap': sum(x[2] for x in one['kills']),
            'tank lost': one['pilot_lost'],
            'lowest health of the tank': min(
                (s['tank'] for s in one['samples'] if s['tank']), default=0),
            # A mission without a base has no such number.
            **({'lowest health of the base': min(base)} if base else {}),
            'longest quiet (s)': quiet(one),
            'scrap left': one['samples'][-1]['bank']}


def by_mission(plays):
    """{file: its plays}, in the order of the campaign."""
    found = {}
    for one in plays:
        found.setdefault(one['file'], []).append(one)
    return found


def middle(plays):
    """The median of every number of measure()."""
    rows = [measure(p) for p in plays]
    return {k: statistics.median(r[k] for r in rows) for k in rows[0]
            if all(k in r for r in rows)}


def verdicts(plays):
    """What the bot's plays say, one line each."""
    found, cost = [], None
    for name, group in by_mission(plays).items():
        n, mid = len(group), middle(group)
        # Runs saved before 2026-12-28 have no reason.
        ends = [(p['stopped_at'], p['lost'], p.get('reason', ''))
                for p in group if not p['won']]
        for step, lost, reason in sorted(set(ends)):
            times = ends.count((step, lost, reason))
            found.append(f'{name}: the bot {"loses" if lost else "hangs"} '
                         f'in step {step + 1}, {times} of {n} times'
                         + (f': {reason}' if reason else ''))
        for i in sorted({i for p in group for i in p['skipped']}):
            found.append(f'{name}: step {i + 1} '
                         f'({group[0]["asked"][i]["goal"]}) was skipped: the '
                         'bot cannot do it')
        for error in sorted({e for p in group for e in p['errors']}):
            found.append(f'{name}: {error}')
        if all(m.get('lowest health of the base', 1) > SAFE_BASE
               and m['lowest health of the tank'] > SAFE_TANK
               and not m['tank lost'] for m in map(measure, group)):
            found.append(f'{name}: neither the base nor the tank was in '
                         'danger')
        times = [step_times(p) for p in group]
        for i in range(max(map(len, times))):
            t = statistics.median([x[i] for x in times if len(x) > i])
            if t > SHARE * mid['minutes'] * 60:
                found.append(f'{name}: step {i + 1} is '
                             f'{t / mid["minutes"] / .6:.0f} % of the mission')
        if cost is not None and mid['lost, in scrap'] < cost:
            found.append(f'{name}: it costs less '
                         f'({mid["lost, in scrap"]:.0f} scrap) than the '
                         f'mission before ({cost:.0f})')
        cost = mid['lost, in scrap']
    return found


def saved():
    return sorted((p.parent.name for p in
                   fights.RUNS.glob(f'*-{KIND}-*/result.json')), reverse=True)


def load(name):
    names = saved()
    if name == 'last' and names:
        name = names[0]
    if name not in names:
        raise Trouble(f'There is no run "{name}". Runs: '
                      + (', '.join(names) or 'none, use play'))
    return json.loads((fights.RUNS / name / 'result.json').read_text())


# --- In words ---------------------------------------------------------------

def overview(data):
    fresh = news(data)
    out = [data['title'], '']
    for n, m in enumerate(data['missions'], 1):
        waves = [threat(s, data) for s in m['steps'] if wave(s, data)]
        out += [f'{n}. {m["title"]} ({m["file"]}, {len(m["steps"])} steps, '
                f'{m["scrap"]} scrap at the start)',
                f'   {m["briefing"]}',
                '   waves, in scrap: ' + (', '.join(map(str, waves))
                                          or 'none by steps'),
                '   speak: ' + ', '.join(f'{k} {v}' for k, v in
                                         speakers(m).items()),
                '   new: ' + (', '.join(f'{name} ({kind})' for kind, name
                                        in fresh[n - 1] if kind != 'build')
                              or 'nothing')]
        if beside(m):
            out.append(f'   beside the steps: {len(m["side_goals"])} side '
                       f'goals, {len(m["radio_lines"])} radio lines')
        built = [name for kind, name in fresh[n - 1] if kind == 'build']
        if built:
            out.append(f'   new to build: {", ".join(built)}')
    return '\n'.join(out)


def ways_to_lose(mission):
    """[(what, the reason the player reads)], besides the last Foundry."""
    found = [(f'{k} dies', v) for k, v in mission['fatal'].items()]
    if mission['time_limit']:
        found.append((f'{mission["time_limit"]:.0f} s for the mission',
                      mission['time_up']))
    return found + [(f'{s["time_limit"]:.0f} s for step {i}',
                     s['time_up'] or mission['time_up'])
                    for i, s in enumerate(mission['steps'], 1)
                    if s['time_limit']]


def action_text(s, data):
    """'spawn_wave skitter,brute = 66 scrap', what a step sets off."""
    what = s['action_arg'] or s['action_count'] or ''
    return f'{s["action"]} {what}'.strip() + (
        f' = {threat(s, data)} scrap' if wave(s, data) else '')


def steps_text(mission, data):
    """One mission, step by step, then what runs beside the steps."""
    out = [f'{mission["title"]}: {mission["briefing"]}',
           *(f'Lost: {what}: {why}' for what, why in ways_to_lose(mission)),
           '']

    def line(s, *more):
        goal = ' '.join(str(x) for x in (s['goal'], s['goal_arg'],
                                         s['goal_count'] or '') if x)
        extra = [f'at {s["marker"]}'] if s['marker'] else []
        if s['action']:
            extra.append(action_text(s, data))
        return f'[{goal}] ' + '; '.join([*extra, *more])

    for i, s in enumerate(mission['steps'], 1):
        may = [f'may build {s["build"]}'] if s['build'] else []
        out += [f'{i:2}. ' + line(s, *may), f'    {s["text"]}']
    for g in mission['side_goals']:
        gives = [f'gives {action_text(g["reward"], data)}'] \
            if g['reward'] else []
        out.append(f' +  {line(g, *gives)}')
        # Its text and the line when it is done come below.
    return '\n'.join(out + [f'    {when}: {text}'
                            for when, text in beside(mission)])


def story(missions):
    """What the player reads, and nothing else."""
    out = []
    for m in missions:
        out += [f'# {m["title"]}', m['briefing'], '',
                *(s['text'] for s in m['steps']), '', m['outro'], '']
        out += [f'({when}: {text})' for when, text in beside(m)]
        for what, lines in (('If you lose', m['losses']),
                            ('When you destroy', m['kills'])):
            out += [f'({what} {k}: {v})' for k, v in lines.items()]
        out += [f'(Mission failed: {why})' for _, why in ways_to_lose(m)]
        out.append('')
    return '\n'.join(out)


def results_text(run, old=None):
    """A run of the bot, and what changed from another."""
    before = by_mission(old['plays']) if old else {}
    out = []
    for name, group in by_mission(run['plays']).items():
        won = sum(p['won'] for p in group)
        out += [f'{name}: {won} of {len(group)} won']
        was = middle(before[name]) if name in before else {}
        for k, v in middle(group).items():
            out.append(f'  {k:26} {v:7.2f}' + (
                f'   was {was[k]:.2f}' if k in was else ''))
        times = [step_times(p) for p in group]
        for i in range(max(map(len, times))):
            t = [x[i] for x in times if len(x) > i]
            s = group[0]['asked'][i]
            out.append(f'  step {i + 1:2} {statistics.median(t):6.0f} s '
                       f'({min(t):.0f} to {max(t):.0f})  {s["goal"]} '
                       f'{s["goal_arg"]}'.rstrip())
        # Runs saved before 2026-12-28 do not have them.
        for i, goal in enumerate(group[0].get('side_goals', [])):
            done = sum(p['side_goals'][i]['done'] for p in group)
            out.append(f'  side goal "{goal["text"]}": done in {done} of '
                       f'{len(group)}, without looking for it')
        out.append('')
    said = verdicts(run['plays'])
    return '\n'.join(out + (['Look at:', *(f'- {x}' for x in said)]
                            if said else ['Nothing stands out.']))


def parser():
    p = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    sub = p.add_subparsers(dest='command', required=True)
    for name in ('show', 'story', 'play'):
        c = sub.add_parser(name)
        c.add_argument('missions', nargs='*', metavar='MISSION')
    c.add_argument('--seeds', type=int, default=SEEDS)
    c.add_argument('--save', default='bot', metavar='SLUG')
    c.add_argument('--against', metavar='RUN')
    sub.add_parser('check')
    sub.add_parser('list')
    c = sub.add_parser('result')
    c.add_argument('run', nargs='?', default='last')
    c.add_argument('--against', metavar='RUN')
    return p


def main(argv=None):
    o = parser().parse_args(argv)
    try:
        if o.command == 'list':
            print('\n'.join(saved()) or 'No runs yet.')
        elif o.command == 'result':
            print(results_text(load(o.run),
                               load(o.against) if o.against else None))
        else:
            data = read()
            if o.command == 'check':
                found = warnings(data)
                for n, step, text in found:
                    print(f'mission {n}' + (f', step {step}' if step else '')
                          + f': {text}')
                print(f'{len(found)} warnings. They are hints, not errors.')
            elif o.command == 'show' and not o.missions:
                print(overview(data))
            elif o.command == 'show':
                print('\n\n'.join(steps_text(m, data)
                                  for m in pick(data, o.missions)))
            elif o.command == 'story':
                print(story(pick(data, o.missions)))
            else:
                old = load(o.against) if o.against else None
                run = {'plays': play(pick(data, o.missions), o.seeds)}
                name = fights.save_run(o.save, run, KIND)
                print(results_text(run, old) + f'\n\nSaved: runs/{name}')
    except ValueError as e:
        sys.exit(f'{e}')


if __name__ == '__main__':
    main()
