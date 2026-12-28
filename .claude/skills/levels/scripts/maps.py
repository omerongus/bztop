#!/usr/bin/env python3
"""Measures a map of the game and draws it: is it fair, is all scrap
reachable, how many ways lead to the enemy, and where they are narrow.

  maps.py list                                   the maps
  maps.py check map_01                           numbers and warnings
  maps.py check map_01 --picture build/m.png     and a picture of it
  maps.py check map_01 --before HEAD             what changed since a commit
  maps.py check campaign/mission_02

Needs Pillow for pictures: uv run --with pillow python maps.py ...
"""
import argparse
import heapq
import json
import math
import re
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(1, str(HERE.parents[1] / 'studio/scripts'))
import game  # noqa: E402

CELL = 48                                       # px of the map
LIMIT = 180                                     # seconds of one Godot
TANK = 260                                      # px/s, Light Tank on flat
NARROW = 200                                    # px: three tanks side by side
UNFAIR = .05                                    # difference between the sides
CONTESTED = .1                                  # of the way: as far from both
MIRRORED = .03                                  # of the cells may differ
STEP_UP = 25                                    # px: height that differs
LAYERS = ('routes', 'scrap', 'narrow')
COLORS = {'': (62, 74, 70), 'closed': (24, 27, 31), 'water': (38, 78, 110)}


# --- Reading a map ----------------------------------------------------------

def maps():
    """Names of the scenes that can be played, the catalog's first."""
    world = game.ROOT / 'world'
    found = [p.relative_to(world).with_suffix('').as_posix()
             for p in world.rglob('*.tscn')
             if p.name != 'match_systems.tscn'
             and 'match_systems.tscn' in p.read_text()]
    catalog = re.findall(r'res://world/([\w/]+)\.tscn',
                         (world / 'map_catalog.gd').read_text())
    return [m for m in catalog if m in found] + sorted(
        set(found) - set(catalog))


def scan(name, version='', cell=CELL):
    """What scan.gd says about a map in a version of the game (game.py)."""
    if name not in maps():
        raise ValueError(f'There is no map "{name}". Maps: '
                         f'{", ".join(maps())}.')
    with game.copy_of(version) as copy, tempfile.NamedTemporaryFile(
            'w', suffix='.json') as f:
        json.dump({'scene': f'res://world/{name}.tscn', 'cell': cell}, f)
        f.flush()
        done = subprocess.run(
            game.command(*game.script(HERE / 'scan.gd', f.name), copy=copy),
            env=game.environment('levels'), capture_output=True, text=True,
            timeout=LIMIT)
    for line in done.stdout.splitlines():
        if line.startswith('MAP '):
            return dict(json.loads(line[4:]), name=name)
    raise RuntimeError('The map could not be read: '
                       + (done.stderr or done.stdout)[-1500:])


class Grid:
    """The cells of a map: open or not, and how far the next wall is."""

    def __init__(self, data):
        self.w, self.h = data['size']
        self.cell = data['cell']
        self.x, self.y = data['area'][:2]
        self.open = [bool(v) for v in data['open']]
        self.room = self._room()

    def index(self, at):
        x = int((at[0] - self.x) / self.cell)
        y = int((at[1] - self.y) / self.cell)
        return (min(max(y, 0), self.h - 1) * self.w
                + min(max(x, 0), self.w - 1))

    def middle(self, i):
        return (self.x + (i % self.w + .5) * self.cell,
                self.y + (i // self.w + .5) * self.cell)

    def near(self, i):
        """(neighbour, distance in cells), diagonals too."""
        x, y = i % self.w, i // self.w
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if (dx or dy) and 0 <= x + dx < self.w and 0 <= y + dy < self.h:
                    yield i + dy * self.w + dx, math.hypot(dx, dy)

    def _room(self):
        """Distance to the nearest closed cell or edge, in cells."""
        far = [math.inf if o else 0 for o in self.open]
        queue = [(0, i) for i, o in enumerate(self.open) if not o]
        for i, o in enumerate(self.open):
            x, y = i % self.w, i // self.w
            if o and (x in (0, self.w - 1) or y in (0, self.h - 1)):
                far[i] = 1
                queue.append((1, i))
        heapq.heapify(queue)
        while queue:
            d, i = heapq.heappop(queue)
            if d > far[i]:
                continue
            for j, step in self.near(i):
                if d + step < far[j]:
                    far[j] = d + step
                    heapq.heappush(queue, (d + step, j))
        return far

    def width(self, i):
        """px from wall to wall around a cell, roughly."""
        return (2 * self.room[i] - 1) * self.cell

    def reachable(self, at):
        seen, todo = {self.start(at)}, [self.start(at)]
        while todo:
            for j, _ in self.near(todo.pop()):
                if self.open[j] and j not in seen:
                    seen.add(j)
                    todo.append(j)
        return seen

    def start(self, at):
        """The open cell nearest to a point: bases stand on closed ground."""
        x, y = at
        return min((i for i, o in enumerate(self.open) if o), key=lambda i:
                   math.dist(self.middle(i), (x, y)))

    def widest(self, a, b, closed=frozenset()):
        """The way whose narrowest cell is as wide as possible: its cells, or
        [] if there is none."""
        a, b = self.start(a), self.start(b)
        best, back = {a: self.room[a]}, {}
        queue = [(-self.room[a], 0, a)]
        while queue:
            room, length, i = heapq.heappop(queue)
            if i == b:
                way = [b]
                while way[-1] != a:
                    way.append(back[way[-1]])
                return way[::-1]
            for j, step in self.near(i):
                if not self.open[j] or j in closed:
                    continue
                new = min(-room, self.room[j])
                if new > best.get(j, 0):
                    best[j], back[j] = new, i
                    heapq.heappush(queue, (-new, length + step, j))
        return []


# --- Judging it -------------------------------------------------------------

def lanes(grid, bases):
    """The separate ways between two bases, widest first: [{width, at}].
    Each one found is closed at its narrowest place to find the next."""
    ends = [grid.middle(grid.start(b['at'])) for b in bases]
    closed, found = set(), []
    while len(found) < 9 and (way := grid.widest(*ends, closed)):
        # Not the ground in front of a base: every way passes there.
        middle = [i for i in way if all(
            math.dist(grid.middle(i), e) > .2 * math.dist(*ends)
            for e in ends)]
        if not middle:
            break
        gate = min(middle, key=lambda i: grid.room[i])
        found.append({'width': round(grid.width(gate)),
                      'at': [round(v) for v in grid.middle(gate)]})
        reach = max(grid.room[gate], 1) + 1.5
        x, y = gate % grid.w, gate // grid.w
        closed |= {i for i in range(grid.w * grid.h)
                   if math.hypot(i % grid.w - x, i // grid.w - y) <= reach}
    return found


def mirrored(data):
    """Share of cells that differ from their mirror image through the middle.
    Half a cell of play: the grids of both halves do not meet exactly."""
    w, h = data['size']
    odd = 0
    for i in range(w * h):
        x, y = i % w, i // w
        twins = [yy * w + xx for yy in range(h - 2 - y, h - y + 1)
                 for xx in range(w - 2 - x, w - x + 1)
                 if 0 <= xx < w and 0 <= yy < h]
        odd += not any(
            data['open'][i] == data['open'][t]
            and data['ground'][i] == data['ground'][t]
            and abs(data['height'][i] - data['height'][t]) < STEP_UP
            for t in twins)
    return odd / (w * h)


def nearest(ways):
    """The base a field belongs to, or None: about as far from both."""
    order = sorted((w, n) for n, w in enumerate(ways) if w >= 0)
    if not order or len(order) > 1 and \
            order[1][0] - order[0][0] < CONTESTED * order[1][0]:
        return None
    return order[0][1]


def judge(data):
    """{lanes, share_open, odd, sides, warnings, ...}: the map in numbers."""
    grid = Grid(data)
    bases, fields = data['bases'], data['fields']
    warnings, sides = [], []
    two = len(bases) == 2
    for n, base in enumerate(bases):
        ways = [f['ways'][n] for f in fields]
        near = [f for f in fields if nearest(f['ways']) == n]
        sides.append({
            'team': base['team'], 'at': base['at'],
            'scrap': sum(f['worth'] for f in near),
            'first': min((w for w in ways if w >= 0), default=-1),
            'load': sum(f['worth'] * f['ways'][n] for f in near)
            / max(sum(f['worth'] for f in near), 1)})
        for f in fields:
            if f['ways'][n] < 0:
                warnings.append(f'{base["team"]} cannot reach the scrap '
                                f'{f["name"]} at {tuple(f["at"])}')
    result = {'contested': sum(f['worth'] for f in fields
                               if nearest(f['ways']) is None),
              'fields': len(fields), 'scrap': sum(f['worth'] for f in fields),
              'share_open': sum(grid.open) / len(grid.open),
              'highest': max(data['height']), 'sides': sides, 'lanes': [],
              'odd': None, 'way': 0, 'warnings': warnings}
    if not two:
        return result
    reach = grid.reachable(bases[0]['at'])
    lost = sum(grid.open) - len(reach)
    if lost > .01 * len(grid.open):
        warnings.append(f'{lost / len(grid.open):.0%} of the map is open '
                        'ground that nobody can reach')
    route = data['route']
    result['way'] = sum(math.dist(a, b) for a, b in zip(route, route[1:]))
    result['lanes'] = lanes(grid, bases)
    if not result['lanes']:
        warnings.append('There is no way from one base to the other')
    elif len(result['lanes']) == 1:
        warnings.append('Only one way leads to the enemy: no flanking')
    for lane in result['lanes'][:1]:
        if lane['width'] < NARROW:
            warnings.append(f'Even the widest way is only {lane["width"]} px '
                            f'at {tuple(lane["at"])}')
    result['odd'] = mirrored(data)
    if result['odd'] > MIRRORED:
        warnings.append(f'{result["odd"]:.0%} of the ground is not mirrored')
    a, b = sides
    for key, words in (('scrap', 'scrap nearer to its base'),
                       ('first', 'way to the first scrap'),
                       ('load', 'mean way to its scrap')):
        if abs(a[key] - b[key]) > UNFAIR * max(a[key], b[key]):
            warnings.append(f'Not even: {words}, {a["team"]} {a[key]:.0f}, '
                            f'{b["team"]} {b[key]:.0f}')
    return result


def describe(name, now, old=None):
    def was(value, unit=''):
        return f'   before {value}{unit}' if old else ''
    o = old or now
    w = [f'{name}: {now["fields"]} fields with {now["scrap"]} scrap'
         + was(o['scrap']),
         f'open ground {now["share_open"]:.0%}, highest point '
         f'{now["highest"]} px' + was(f'{o["share_open"]:.0%}')]
    for i, s in enumerate(now['sides']):
        w.append(f'{s["team"]:5} base {tuple(s["at"])}: {s["scrap"]} scrap '
                 f'is nearer to it, the first {s["first"]:.0f} px away')
        if old and i < len(old['sides']):
            w[-1] += was(f'{old["sides"][i]["scrap"]}, '
                         f'{old["sides"][i]["first"]:.0f}', ' px')
    if now['way']:
        w.append(f'between them: {now["contested"]} scrap'
                 + was(o['contested']))
        w.append(f'base to base {now["way"]:.0f} px, {now["way"] / TANK:.0f} s '
                 'in a Light Tank on flat ground' + was(f'{o["way"]:.0f}'))
        w.append(f'{len(now["lanes"])} ways to the enemy, narrowest place of '
                 'each: ' + ', '.join(f'{x["width"]} px at {tuple(x["at"])}'
                                      for x in now['lanes'])
                 + was(len(o['lanes'])))
        w.append(f'not mirrored: {now["odd"]:.1%} of the ground'
                 + (was(f'{o["odd"]:.1%}') if o['odd'] is not None else ''))
    w += [f'WARNING {x}' for x in now['warnings']] or ['No warnings.']
    return '\n'.join(w)


# --- Drawing it -------------------------------------------------------------

def draw(data, found, layers=LAYERS, width=1400):
    """A picture of the map from above."""
    from PIL import Image, ImageDraw, ImageFont
    (w, h), cell = data['size'], data['cell']
    left, top = data['area'][:2]
    tallest = max(max(data['height']), 1)
    pixels = []
    for i in range(w * h):
        kind = data['kinds'][data['ground'][i]]
        if not data['open'][i]:
            color = COLORS['water' if 'ake' in kind or 'ater' in kind
                           else 'closed']
        else:
            color = COLORS['']
            if kind:                            # rubble, swamp: slower
                color = (86, 78, 58)
        light = .85 + .75 * max(data['height'][i], 0) / tallest
        pixels.append(tuple(min(255, int(c * light)) for c in color))
    image = Image.new('RGB', (w, h))
    image.putdata(pixels)
    k = width / w
    image = image.resize((width, round(h * k)), Image.Resampling.NEAREST)
    pen = ImageDraw.Draw(image)
    font = ImageFont.load_default(18)

    def at(p):
        return ((p[0] - left) / cell * k, (p[1] - top) / cell * k)

    def ring(p, radius, color, words='', thick=3):
        x, y = at(p)
        r = max(radius / cell * k, 6)
        pen.ellipse((x - r, y - r, x + r, y + r), outline=color, width=thick)
        if words:
            pen.text((x, y), words, color, font, anchor='mm',
                     stroke_width=3, stroke_fill=(0, 0, 0))
    if 'routes' in layers and len(data['route']) > 1:
        pen.line([at(p) for p in data['route']], (240, 240, 240), 3)
    if 'scrap' in layers:
        for f in data['fields']:
            ring(f['at'], f['radius'], (255, 184, 64), str(f['worth']))
    if 'narrow' in layers:
        for lane in found['lanes']:
            ring(lane['at'], lane['width'] / 2, (255, 110, 90),
                 str(lane['width']))
    for b in data['bases']:
        ring(b['at'], 130, {'blue': (90, 160, 255), 'red': (255, 90, 90)}.get(
            b['team'], (200, 200, 200)), b['team'], 5)
    return image


# --- Commands ---------------------------------------------------------------

def parser():
    p = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest='command', required=True, metavar='command')
    sub.add_parser('list', help='the maps')
    c = sub.add_parser('check', help='measure a map')
    c.add_argument('map')
    c.add_argument('--before', metavar='COMMIT', help='compare with it')
    c.add_argument('--picture', metavar='FILE.png')
    return p


def work(o):
    if o.command == 'list':
        return print('\n'.join(maps()))
    data = scan(o.map)
    now = judge(data)
    print(describe(o.map, now, judge(scan(o.map, o.before))
                   if o.before else None))
    if o.picture:
        path = Path(o.picture)
        path.parent.mkdir(parents=True, exist_ok=True)
        draw(data, now).save(path)
        print(f'Picture: {path}')


def main():
    try:
        work(parser().parse_args())
    except (ValueError, RuntimeError, OSError) as e:
        sys.exit(f'maps.py: {e}')
    except ImportError as e:
        sys.exit(f'maps.py: {e}. Run it with: uv run --with pillow python '
                 f'{" ".join(sys.argv)}')


if __name__ == '__main__':
    main()
