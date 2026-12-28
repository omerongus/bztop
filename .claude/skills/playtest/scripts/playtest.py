#!/usr/bin/env python3
"""Plays a situation of the real game and shows it: a clip, a sheet of
pictures, and a report of what happened.

  playtest.py situations                       what can be played
  playtest.py play skirmish:map_02 --from 90   AI against AI, 90 s into it
  playtest.py play battle:map_01 --blue "6 light_tank" --red "10 skitter"
  playtest.py play endless --wave 5 --from 40 --seconds 10
  playtest.py play mission:2 --camera player
  playtest.py play battle:map_01 --red "3 brute" --camera spot --spot 200,-100
  playtest.py play skirmish:map_01 --script /path/probe.gd
  playtest.py list                             earlier plays
  playtest.py show 20261228-0130-00            its report again
  playtest.py at 20261228-0130-00 4.2 .5 .4    what stands at a spot of the clip
  playtest.py window skirmish:map_01           a person plays; F9 marks a moment

Look at the sheet: "sheet:" in the report is a picture with moments of the
clip. The same seed and the same game give nearly the same match.

--script adds a node of yours to the running game: a GDScript file that
extends Node. What it prints is in the report.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from collections import Counter
from pathlib import Path

sys.path.append(str(Path(__file__).resolve().parents[2] / 'studio/scripts'))
import game  # noqa: E402
import places  # noqa: E402

HERE = Path(__file__).resolve().parent
FPS = 15                                        # as in play.gd
SIZE = '1280x720'                               # px of the picture
SHEET = 6                                       # moments on the sheet
NEAR = .06                                      # of the picture: "at the spot"
TIME_LIMIT = 900                                # seconds one play may take
CAMERAS = {'action': 'where the fight is', 'player': "the player's view",
           'map': 'the whole map', 'spot': 'one spot'}
DEFAULTS = {'from': 0, 'seconds': 8, 'camera': 'action', 'spot': [0, 0],
            'fog': False, 'difficulty': 1, 'blue': '', 'red': '', 'wave': 0,
            'seed': 1, 'script': ''}
MOST_SECONDS = 60                               # of a clip


def plays():
    folder = places.LOCAL / 'plays'
    folder.mkdir(parents=True, exist_ok=True)
    return folder


# --- What can be played -----------------------------------------------------

def _value(text, name):
    found = re.search(rf'^{name} = "(.*)"$', text, re.M)
    return found[1] if found else ''


def situations():
    """{key: {title, scene, commanders}}, read from the game's catalogs."""
    found = {}
    catalog = (places.ROOT / 'world/map_catalog.gd').read_text()
    maps = re.findall(r'name = "([^"]+)".*?path = "([^"]+)"', catalog)
    for kind, title in (('skirmish', 'Skirmish on {}'),
                        ('battle', 'Two armies on {}')):
        for name, path in maps:
            found[f'{kind}:{Path(path).stem}'] = {
                'title': title.format(name), 'scene': path,
                'commanders': kind == 'skirmish'}
    found['endless'] = {'title': 'Endless sector', 'commanders': True,
                        'scene': 'res://endless/sector.tscn'}
    for folder, key, title in (('campaign/missions', 'mission', 'Mission'),
                               ('tutorial/missions', 'tutorial', 'Tutorial')):
        files = sorted((places.ROOT / folder).glob('*.tres'))
        for i, path in enumerate(files, 1):
            text = path.read_text()
            scene = _value(text, 'map') or 'res://world/tutorial_map.tscn'
            found[f'{key}:{i}'] = {
                'title': f'{title} {i}: {_value(text, "title")}',
                'scene': scene, 'commanders': False, 'number': i - 1}
    found['menu'] = {'title': 'Main menu', 'commanders': False,
                     'scene': 'res://ui/main_menu.tscn'}
    return found


def units():
    """The units an army can have."""
    built = {p.stem for p in (places.ROOT / 'data/buildables').glob('*.tres')
             if (places.ROOT / f'data/units/{p.stem}.tres').exists()}
    brood = re.search(r'const SCENES.*?\{(.*?)\}', (
        places.ROOT / 'units/brood/brood.gd').read_text(), re.S)
    return sorted(built | set(re.findall(r'"(\w+)":', brood[1])))


def army(text):
    """'5 light_tank + scout' -> {'light_tank': 5, 'scout': 1}"""
    result, known = {}, units()
    for part in filter(None, re.split(r'[+,]', text)):
        found = re.fullmatch(r'\s*(?:(\d+)\s+)?(\w+)\s*', part)
        if not found or found[2] not in known:
            raise ValueError(f'"{part.strip()}" is no unit. Write for example '
                             f'"5 light_tank + 2 scout". Units: '
                             + ', '.join(known))
        result[found[2]] = result.get(found[2], 0) + int(found[1] or 1)
    return result


def plan(situation, options):
    """The JSON for play.gd. options: like DEFAULTS."""
    known = situations()
    if situation not in known:
        raise ValueError(f'There is no situation {situation}. There are: '
                         + ', '.join(known))
    s, o = known[situation], {**DEFAULTS, **options}
    if o['camera'] not in CAMERAS:
        raise ValueError(f'Cameras: {", ".join(CAMERAS)}.')
    if not 0 < float(o['seconds']) <= MOST_SECONDS:
        raise ValueError(f'A clip lasts up to {MOST_SECONDS} seconds.')
    if o['script'] and not Path(o['script']).is_file():
        raise ValueError(f'There is no script {o["script"]}.')
    return {'scene': s['scene'], 'commanders': s['commanders'],
            'mission': s.get('number', 0), 'seed': int(o['seed']),
            'skip': float(o['from']), 'seconds': float(o['seconds']),
            'camera': o['camera'], 'spot': [float(v) for v in o['spot']],
            'fog': bool(o['fog']), 'difficulty': int(o['difficulty']),
            'blue': army(o['blue']), 'red': army(o['red']),
            'wave': int(o['wave']), 'by_hand': False,
            'script': str(Path(o['script']).resolve()) if o['script'] else ''}


# --- Playing ----------------------------------------------------------------

def _start(plan_, folder, log, window=False):
    """Godot's process for one play."""
    game.refresh_copy()
    file = folder / 'plan.json'
    file.write_text(json.dumps({**plan_, 'out': str(folder)}))
    # Without a graphics card in the virtual screen, OpenGL runs on the
    # processor: slow, but the pictures are the same.
    args = game.command(
        '--rendering-method', 'gl_compatibility', '--resolution', SIZE,
        *([] if window else ['--fixed-fps', 60, '--audio-driver', 'Dummy']),
        *game.script(HERE / 'play.gd', file), headless=False)
    screen = [] if window else ['xvfb-run', '-a', '-s', '-screen 0 '
                                + SIZE + 'x24']
    return subprocess.Popen([*screen, *args], stdout=log,
                            stderr=subprocess.STDOUT,
                            env=game.environment(f'play_{folder.name}'
                                                 if not window else 'window'))


def new_folder():
    stamp = time.strftime('%Y%m%d-%H%M')
    for i in range(100):
        folder = plays() / f'{stamp}-{i:02}'
        try:
            folder.mkdir()
            return folder
        except FileExistsError:
            continue
    raise ValueError('Too many plays in one minute.')


def play(situation, options):
    """Plays and records. Returns the report (see report())."""
    if not shutil.which('xvfb-run') or not shutil.which('ffmpeg'):
        raise ValueError('This needs xvfb-run and ffmpeg.')
    ready = plan(situation, options)
    folder = new_folder()
    with tempfile.TemporaryFile('w+') as log:
        process = _start(ready, folder, log)
        try:
            process.wait(TIME_LIMIT)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
        log.seek(0)
        text = log.read()
    result = report(text, process.returncode)
    if not result['moments']:
        raise ValueError('The game recorded nothing:\n' + text[-1500:])
    _film(folder, len(result['moments']))
    result.update(id=folder.name, situation=situation,
                  title=situations()[situation]['title'],
                  options={**DEFAULTS, **options}, fps=FPS,
                  commit=game.git('describe', '--always', '--dirty').strip())
    places.write(folder / 'play.json', result)
    return result


def _film(folder, count):
    """The clip and the sheet, from the pictures."""
    pictures = ['-framerate', str(FPS), '-i', str(folder / '%05d.jpg')]
    every = max(1, count // SHEET)
    rows = -(-min(SHEET, count) // 2)
    for args in (
            [*pictures, '-c:v', 'libx264', '-crf', '20', '-preset', 'fast',
             '-pix_fmt', 'yuv420p', '-movflags', '+faststart',
             str(folder / 'clip.mp4')],
            [*pictures, '-vf', f"select='not(mod(n,{every}))',scale=800:-1,"
             f'tile=2x{rows}:padding=6', '-frames:v', '1', '-update', '1',
             '-q:v', '4',
             str(folder / 'sheet.jpg')]):
        done = subprocess.run(['ffmpeg', '-y', '-v', 'error', *args],
                              capture_output=True, text=True)
        if done.returncode:
            raise RuntimeError(f'ffmpeg: {done.stderr[-500:]}')


def report(text, code=0):
    """What the game printed, sorted: {moments, events, samples, errors,
    printed}."""
    result = {'moments': [], 'events': [], 'samples': [], 'printed': []}
    for line in text.splitlines():
        if line.startswith('PLAY '):
            what = json.loads(line[5:])
            kind = what['kind']
            if kind == 'moment':
                result['moments'].append(what)
            elif kind == 'sample':
                result['samples'].append(what)
            elif kind != 'done':
                result['events'].append(what)
        elif line.startswith('PROBE'):
            result['printed'].append(line)
    errors = Counter(m[0].strip() for m in game.BROKEN.finditer(text))
    if code:
        errors[f'The game ended with code {code}'] += 1
    result['errors'] = [f'{e} ({n}x)' if n > 1 else e
                        for e, n in errors.items()]
    return result


def load(name):
    path = plays() / Path(name).name / 'play.json'
    if not path.exists():
        raise ValueError(f'There is no play {name} on this machine. '
                         'See: playtest.py list')
    return json.loads(path.read_text())


def saved():
    """The plays of this machine, newest first."""
    found = []
    for path in sorted(plays().glob('*/play.json'), reverse=True):
        p = json.loads(path.read_text())
        found.append({k: p[k] for k in ('id', 'title', 'situation', 'options',
                                        'commit')}
                     | {'errors': len(p['errors'])})
    return found


def at(name, seconds, x, y):
    """What stands at a spot (x, y from 0 to 1) of the clip, as text."""
    p = load(name)
    i = min(len(p['moments']) - 1, max(0, round(seconds * p['fps'])))
    m = p['moments'][i]
    aspect = m['size'][1] / m['size'][0]

    def far(u):
        return ((u[2] - x) ** 2 + ((u[3] - y) * aspect) ** 2) ** .5
    near = sorted((u for u in m['units'] if far(u) < NEAR), key=far)
    lines = [f'the play {p["id"]} ({p["title"]}), second {i / p["fps"]:.1f} '
             f'of the clip, match time {m["time"]:.1f} s']
    if m.get('shown'):
        x0, y0, x1, y1 = m['shown']
        lines.append(f'map point ({x0 + x * (x1 - x0):.0f}, '
                     f'{y0 + y * (y1 - y0):.0f})')
    lines += [f'{u[0]}, {u[1]}, at ({u[4]}, {u[5]}), health {u[6]:.0%}'
              + (f', {u[7]}' if u[7] else '') for u in near]
    if not near:
        lines.append('No unit stands there.')
    return {'text': '\n'.join(lines), 'file': m['file'] + '.jpg'}


def mark(name, seconds, x, y):
    """The same, with a picture where the spot has a circle."""
    out = at(name, seconds, x, y)
    path = places.files() / f'{os.urandom(6).hex()}.png'
    w, h = load(name)['moments'][0]['size']
    size = 60
    box = (f'drawbox=x={x * w - size / 2:.0f}:y={y * h - size / 2:.0f}:'
           f'w={size}:h={size}:color=0xff50c8:t=3')
    done = subprocess.run(
        ['ffmpeg', '-y', '-v', 'error', '-i',
         str(plays() / Path(name).name / out['file']), '-vf', box, str(path)],
        capture_output=True, text=True)
    if done.returncode:
        raise RuntimeError(f'ffmpeg: {done.stderr[-500:]}')
    return {'text': out['text'], 'picture': path.name}


# --- A person plays ---------------------------------------------------------

def window(situation, options):
    """Opens the game in a window. Returns (process, folder); finish() makes
    a play of the moments that the person marked with F9."""
    ready = plan(situation, options)
    ready.update(by_hand=True, commanders=False, camera='player', fog=True)
    if situation.startswith('skirmish') or situation == 'endless':
        ready['keep_enemy'] = True
    folder = new_folder()
    with open(folder / 'log.txt', 'w') as log:
        return _start(ready, folder, log, window=True), folder


def finish(folder, situation, options, code=0):
    result = report((folder / 'log.txt').read_text(), code)
    result.update(id=folder.name, situation=situation, by_hand=True,
                  title='You played: ' + situations()[situation]['title'],
                  options={**DEFAULTS, **options}, fps=1,
                  commit=game.git('describe', '--always', '--dirty').strip())
    places.write(folder / 'play.json', result)
    return result


# --- Commands ---------------------------------------------------------------

def describe(p):
    """The report as text."""
    folder = plays() / p['id']
    lines = [f'{p["id"]}  {p["title"]}  ({p["commit"]})']
    if p['moments']:
        lines.append(f'match time {p["moments"][0]["time"]:.0f} to '
                     f'{p["moments"][-1]["time"]:.0f} s')
    for name in ('sheet.jpg', 'clip.mp4'):
        if (folder / name).exists():
            lines.append(f'{name.split(".")[0]}: {folder / name}')
    if p['samples']:
        lines.append('\ntime   blue: units worth scrap    red: units worth '
                     'scrap')
        step = max(1, len(p['samples']) // 12)
        for s in p['samples'][::step]:
            b, r = s['sides']['blue'], s['sides']['red']
            lines.append(f'{s["time"]:5.0f} {b["units"]:12} {b["worth"]:5} '
                         f'{b["scrap"]:5} {r["units"]:14} {r["worth"]:5} '
                         f'{r["scrap"]:5}')
    if p['events']:
        lines.append('\nwhat happened (the last 25):')
        lines += [f'{e["time"]:6.1f}  {e["kind"]}: {e["text"]}'
                  + (f' at ({e["at"][0]}, {e["at"][1]})' if e['at'] else '')
                  for e in p['events'][-25:]]
    if p['printed']:
        lines += ['\nyour script printed:', *p['printed'][-100:]]
    lines += ['\nerrors:', *p['errors']] if p['errors'] else ['\nno errors']
    return '\n'.join(lines)


def _spot(text):
    try:
        x, y = map(float, text.split(','))
        return [x, y]
    except ValueError:
        raise argparse.ArgumentTypeError('write a spot as X,Y') from None


def parser():
    p = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = p.add_subparsers(dest='command', required=True)
    commands.add_parser('situations')
    commands.add_parser('list')
    commands.add_parser('show').add_argument('id')
    c = commands.add_parser('at')
    c.add_argument('id')
    for name in ('seconds', 'x', 'y'):
        c.add_argument(name, type=float)
    for name in ('play', 'window'):
        c = commands.add_parser(name)
        c.add_argument('situation')
        c.add_argument('--from', type=float, default=0, dest='from',
                       metavar='S', help='match time when the clip starts')
        c.add_argument('--seconds', type=float, default=8)
        c.add_argument('--camera', choices=CAMERAS, default='action')
        c.add_argument('--spot', type=_spot, default=[0, 0], metavar='X,Y',
                       help='middle of the armies, and of --camera spot '
                       '(write --spot=-200,50 if it starts with a minus)')
        c.add_argument('--blue', default='', metavar='ARMY')
        c.add_argument('--red', default='', metavar='ARMY')
        c.add_argument('--wave', type=int, default=0,
                       help='endless: the first wave')
        c.add_argument('--fog', action='store_true')
        c.add_argument('--difficulty', type=int, choices=(0, 1, 2), default=1)
        c.add_argument('--seed', type=int, default=1)
        c.add_argument('--script', default='', metavar='FILE.gd')
    return p


def main():
    o = vars(parser().parse_args())
    command = o.pop('command')
    try:
        if command == 'situations':
            for key, s in situations().items():
                print(f'{key:18} {s["title"]}')
            print('\nunits:', ', '.join(units()))
        elif command == 'list':
            for p in saved():
                print(p['id'], p['title'],
                      f'({p["errors"]} errors)' if p['errors'] else '')
        elif command == 'show':
            print(describe(load(o['id'])))
        elif command == 'at':
            print(at(o['id'], o['seconds'], o['x'], o['y'])['text'])
        elif command == 'play':
            print(describe(play(o.pop('situation'), o)))
        elif command == 'window':
            situation = o.pop('situation')
            process, folder = window(situation, o)
            print(describe(finish(folder, situation, o, process.wait())))
    except (ValueError, RuntimeError) as e:
        sys.exit(str(e))


if __name__ == '__main__':
    main()
