#!/usr/bin/env -S uv run -q --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow"]
# ///
"""Pictures of the real game: HUD, menus, maps and fights, before and now.

  screens.py list                                  screens, and your drafts
  screens.py hud --shot a.png                      last commit against now
  screens.py hud --shot a.png --panel TankPanel    only that panel, enlarged
  screens.py critical --shot a.png --before HEAD~3
  screens.py hud --shot a.png --now draft:round    a draft against the commit
  screens.py hud --shot a.png --before draft:a --now draft:b
  screens.py hud --panels                          panels, their size and file
  screens.py hud --at .1 .95                       what is at that spot (0-1)

A draft is a folder build/drafts/NAME with changed or new files, each at its
path in the project (build/drafts/round/ui/hud/tank_panel.gd). The game itself
does not change, so you can compare several ideas and then keep one.

More screens: screens.toml, and the states in screens.gd.
"""
import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
import tomllib
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

sys.path.append(str(Path(__file__).resolve().parents[2] / 'studio/scripts'))
import game  # noqa: E402
import places  # noqa: E402

HERE = Path(__file__).resolve().parent
SIZE = '1920x1080'                              # px, a common full screen
SCENE = 'res://world/map_01.tscn'
TIME_LIMIT = 180                                # seconds one picture may take
MARGIN = .01                                    # of the picture, round a panel
KEPT = 120                                      # files; older pictures go
MOST_ZOOM = 4                                   # times a panel is enlarged
SHEET_WIDTH = 1600                              # px of a --shot picture
NOISE = 24                                      # of 255: water and dust move
PINK = (255, 80, 200)
FIELDS = ('name', 'type', 'own', 'file', 'text', 'depth', 'x', 'y', 'w', 'h')


# --- Which screens ----------------------------------------------------------

def screens():
    """{key: {title, group, scene, state, wait, blue, red, mission, wave}}"""
    usual = {'scene': SCENE, 'state': '', 'wait': 1.0, 'blue': '', 'red': '',
             'mission': 0, 'wave': 0}
    found = {}
    groups = tomllib.loads((HERE / 'screens.toml').read_text())
    for group, those in groups.items():
        for key, about in those.items():
            found[key] = {**usual, 'group': group, **about}
    catalog = (places.ROOT / 'world/map_catalog.gd').read_text()
    maps = re.findall(r'name = "([^"]+)".*?path = "([^"]+)"', catalog)
    for name, path in maps:
        found[Path(path).stem] = {**usual, 'group': 'The field',
                                  'title': f'Map: {name}', 'scene': path,
                                  'state': 'whole_map'}
    return found


def army(text):
    """'2 scout + brute' -> {'scout': 2, 'brute': 1}"""
    parts = [p.split() for p in text.split('+') if p.strip()]
    return {p[-1]: int(p[0]) if len(p) > 1 else 1 for p in parts}


def versions(count=20):
    """[[commit, text]] of the last changes to the game."""
    log = game.git('log', f'-{count}', '--format=%h%x09%ad %s',
                   '--date=short', '--', '*.gd', '*.tscn', '*.tres',
                   '*.gdshader', 'assets', ':!tests', ':!.claude')
    return [line.split('\t', 1) for line in log.splitlines()]


def stamp(version=''):
    """Changes when that version of the game, or this tool, does."""
    if not version:
        files = game._working()[0]
    elif version.startswith(game.DRAFT):
        files = game._drafted(version)[0]
    else:
        files = game.git('rev-parse', '--verify', f'{version}^{{commit}}')
    own = [(HERE / f).read_text() for f in ('screens.gd', 'screens.toml')]
    return hashlib.sha1(json.dumps([files, own, SIZE], sort_keys=True)
                        .encode()).hexdigest()[:16]


# --- Pictures ---------------------------------------------------------------

def shoot(key, version=''):
    """{picture, panels, units, errors} of one screen. picture is a path.
    Kept until that version of the game changes."""
    known = screens()
    if key not in known:
        raise ValueError(f'There is no screen "{key}". There are: '
                         + ', '.join(known))
    folder = places.LOCAL / 'screens'
    folder.mkdir(parents=True, exist_ok=True)
    base = folder / f'{key}-{stamp(version)}'
    ready = base.with_suffix('.json')
    if ready.exists():
        return json.loads(ready.read_text())
    if not shutil.which('xvfb-run'):
        raise ValueError('This needs xvfb-run.')
    picture, plan = base.with_suffix('.png'), base.with_suffix('.plan')
    s = known[key]
    plan.write_text(json.dumps({**s, 'blue': army(s['blue']),
                                'red': army(s['red']), 'out': str(picture)}))
    with game.copy_of(version) as copy:
        try:
            done = subprocess.run(
                ['xvfb-run', '-a', '-s', f'-screen 0 {SIZE}x24',
                 *game.command('--rendering-method', 'gl_compatibility',
                               '--resolution', SIZE, '--fixed-fps', 60,
                               '--audio-driver', 'Dummy',
                               *game.script(HERE / 'screens.gd', plan),
                               headless=False, copy=copy)],
                env=game.environment(f'screen_{key}'), text=True,
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                timeout=TIME_LIMIT)
        except subprocess.TimeoutExpired:
            raise ValueError(f'The game did not reach the screen {key} in '
                             f'{TIME_LIMIT} s.') from None
    plan.unlink()
    errors = list(dict.fromkeys(
        m[0].strip() for m in game.BROKEN.finditer(done.stdout)))
    found = re.search(r'^SCREEN (.*)$', done.stdout, re.M)
    if not found or not picture.exists():
        raise ValueError(f'The game did not reach the screen {key}:\n'
                         + ('\n'.join(errors[:5]) or done.stdout[-1500:]))
    result = {**json.loads(found[1]), 'picture': str(picture),
              'errors': errors}
    result['panels'] = [dict(zip(FIELDS, p)) for p in result['panels']]
    places.write(ready, result)
    files = sorted(folder.glob('*-*.*'), key=lambda f: f.stat().st_mtime)
    for f in files[:-KEPT]:
        f.unlink(missing_ok=True)
    return result


def panels(shot):
    """The panels with a class of the game, parents first."""
    return [p for p in shot['panels'] if p['own'] and p['w'] * p['h'] < .95]


def find_panel(shot, name):
    return next((p for p in shot['panels'] if name in (p['type'], p['name'])),
                None)


def area(shots, name):
    """The part of the picture that holds the panel in all of them, as
    (x, y, right, bottom), 0-1."""
    found = [p for s in shots if (p := find_panel(s, name))]
    if not found:
        raise ValueError(f'There is no panel "{name}" on this screen. There '
                         'are: ' + ', '.join(dict.fromkeys(
                             p['type'] for p in panels(shots[-1]))))
    return (max(0, min(p['x'] for p in found) - MARGIN),
            max(0, min(p['y'] for p in found) - MARGIN),
            min(1, max(p['x'] + p['w'] for p in found) + MARGIN),
            min(1, max(p['y'] + p['h'] for p in found) + MARGIN))


def crop(picture, box):
    w, h = picture.size
    return picture.crop((round(box[0] * w), round(box[1] * h),
                         round(box[2] * w), round(box[3] * h)))


def changed(before, now):
    """The part of the picture that differs, as (x, y, right, bottom) 0-1, or
    None. The game world moves a little, so this is exact only for menus."""
    a, b = (Image.open(s['picture']).convert('RGB') for s in (before, now))
    if a.size != b.size:
        return 0, 0, 1, 1
    mask = ImageChops.difference(a, b).convert('L').point(
        lambda v: 255 if v > NOISE else 0)
    box = mask.getbbox()
    w, h = a.size
    return box and (box[0] / w, box[1] / h, box[2] / w, box[3] / h)


def sheet(shots, titles, panel=''):
    """The versions in one picture: side by side if they are narrow."""
    box = area(shots, panel) if panel else (0, 0, 1, 1)
    parts = [crop(Image.open(s['picture']).convert('RGB'), box)
             for s in shots]
    w, h = parts[0].size
    beside = w < 1.6 * h * len(parts) and panel
    room = SHEET_WIDTH // len(parts) if beside else SHEET_WIDTH
    zoom = min(MOST_ZOOM, room / w)
    zoom = int(zoom) if zoom > 1 else zoom
    size = round(w * zoom), round(h * zoom)
    line, gap = 18, 8
    step = (size[0] + gap, 0) if beside else (0, size[1] + line + gap)
    out = Image.new('RGB', (size[0] + step[0] * (len(parts) - 1),
                            size[1] + line + step[1] * (len(parts) - 1)))
    pen = ImageDraw.Draw(out)
    for i, (part, title) in enumerate(zip(parts, titles)):
        x, y = step[0] * i, step[1] * i
        pen.text((x + 4, y + 3), title, fill='white')
        out.paste(part.resize(size, Image.Resampling.NEAREST if zoom > 1
                              else Image.Resampling.LANCZOS), (x, y + line))
    return out


# --- Pointing ---------------------------------------------------------------

def at(shot, x, y):
    """(text, panel) of what stands at a spot (0-1) of the picture."""
    under = [p for p in shot['panels'] if p['x'] <= x <= p['x'] + p['w']
             and p['y'] <= y <= p['y'] + p['h'] and p['w'] * p['h'] < .95]
    if under:
        # The smallest is what a person means; its parents say where it is.
        under.sort(key=lambda p: p['w'] * p['h'])
        p = under[0]
        names = [q['type'] for q in reversed(under[1:]) if q['own']]
        text = p['type'] + (f' "{p["text"]}"' if p['text'] else '')
        if names:
            text += ' in ' + ' > '.join(dict.fromkeys(names))
        return f'{text}, drawn by {p["file"]}', p
    near = sorted(shot['units'], key=lambda u: (u[2] - x)**2 + (u[3] - y)**2)
    if near and (near[0][2] - x)**2 + (near[0][3] - y)**2 < .03**2:
        u = near[0]
        return f'{u[0]} ({u[1]}) at map {u[4]}, {u[5]}', None
    return 'the ground, no panel', None


def marked(key, version, spots, strokes, panel=''):
    """What the owner points at: (text for the agent, picture)."""
    shot = shoot(key, version)
    title = screens()[key]['title']
    lines = [f'the screen "{title}" ({key})'
             + (f', version {version}' if version else '')]
    picture = Image.open(shot['picture']).convert('RGB')
    w, h = picture.size
    pen = ImageDraw.Draw(picture)
    for x, y in spots:
        lines.append(f'Spot {x:.3f}, {y:.3f}: {at(shot, x, y)[0]}')
        pen.ellipse((x * w - 12, y * h - 12, x * w + 12, y * h + 12),
                    outline=PINK, width=3)
    for line in strokes:
        pen.line([(x * w, y * h) for x, y in line], fill=PINK, width=4)
        middle = [sum(v) / len(line) for v in zip(*line)]
        lines.append(f'Drawing around {middle[0]:.3f}, {middle[1]:.3f}: '
                     + at(shot, *middle)[0])
    if panel and find_panel(shot, panel):
        lines.append(f'The owner looks at {panel} only.')
        picture = crop(picture, area([shot], panel))
    return '\n'.join(lines), picture


# --- Command line -----------------------------------------------------------

def show_list():
    group = ''
    for key, s in screens().items():
        if s['group'] != group:
            group = s['group']
            print(group)
        print(f'  {key:14}{s["title"]}')
    print('Drafts: ' + (', '.join(game.drafts()) or 'none'))


def main():
    p = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('screen', help='a screen of `list`')
    p.add_argument('--shot', metavar='FILE.png')
    p.add_argument('--before', default='HEAD', metavar='VERSION',
                   help='a commit, draft:NAME, or none (default: HEAD)')
    p.add_argument('--now', default='', metavar='VERSION',
                   help='the same (default: the working files)')
    p.add_argument('--panel', default='', metavar='NAME',
                   help='show only this panel, e.g. TankPanel')
    p.add_argument('--panels', action='store_true')
    p.add_argument('--at', nargs=2, type=float, metavar=('X', 'Y'))
    a = p.parse_args()
    if a.screen == 'list':
        return show_list()
    now = shoot(a.screen, a.now)
    if a.at:
        print(at(now, *a.at)[0])
    if a.panels:
        w, h = Image.open(now['picture']).size
        for q in panels(now):
            print(f'{q["type"]:20}{q["w"] * w:5.0f} x {q["h"] * h:<5.0f}'
                  f'at {q["x"]:.3f}, {q["y"]:.3f}  {q["file"]}')
    if a.shot or not (a.at or a.panels):
        shots, titles = [now], [f'Now ({a.now or "working files"})']
        if a.before != 'none':
            shots.insert(0, shoot(a.screen, a.before))
            titles.insert(0, f'Before ({a.before})')
        file = Path(a.shot or places.LOCAL / f'screens/{a.screen}.png')
        file.parent.mkdir(parents=True, exist_ok=True)
        sheet(shots, titles, a.panel).save(file)
        print(f'picture: {file}')
        if len(shots) > 1:
            box = changed(*shots)
            print('changed: ' + (', '.join(f'{v:.3f}' for v in box)
                                 + ' (left, top, right, bottom)'
                                 if box else 'nothing'))
    for e in now['errors'][:8]:
        print(e)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, RuntimeError) as e:
        sys.exit(f'screens.py: {e}')
