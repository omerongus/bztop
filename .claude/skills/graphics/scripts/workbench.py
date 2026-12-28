#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "scipy", "pillow", "shapely>=2.1"]
# ///
"""See what a change to a unit's part list does: as one picture, or live.

For agents, one command, one picture and a few lines of text:
  workbench.py brute --shot a.png                       before and now
  workbench.py brute --shot a.png --set 'skull width=12'     try a value
  workbench.py brute --shot a.png --sweep 'team sac=4,6,8'   compare values
  workbench.py brute --set 'skull width=12' --save      write it to the code
  workbench.py brute --at 25,-4                         what draws that spot
  workbench.py brute --shot a.png --film                the glow through a breath
  workbench.py --notes [KEY]                            open review notes
  workbench.py brute --reply 2 'Built, have a look'     answer a note

Every one of these also prints what the owner sent since the last command.

To ask the owner, who answers on the page by clicking a picture:
  workbench.py brute --ask 'Which skull?' --sweep 'skull width=6,9,12' --wait
  workbench.py brute --ask 'Which draft?' --picture a.png --picture b.png --wait

For people, a page:
  workbench.py [KEY]

Run it with `uv run`, which brings the Python packages. The rulers on a
--shot picture are unit coordinates, the ones the part list uses.

The page redraws when a file in sfgfx/ changes and shows the unit now and as of
any commit, close up and at game size on the game's terrain. Numbers written as
knob(...) in the part list get a slider. Notes (a spot, a drawing, slider values,
a pasted picture) go to docs/design/art-notes/ with the source lines that drew
what they point at.
"""
import argparse
import ast
import base64
import hashlib
import importlib
import io
import json
import math
import multiprocessing
import os
import re
import socket
import subprocess
import sys
import tempfile
import threading
import time
import traceback
import types
import webbrowser
from collections import Counter, OrderedDict
from datetime import date
from functools import lru_cache
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

import numpy as np
from PIL import Image, ImageDraw
from shapely.geometry import Point

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE))
from sfgfx import bake, checks, geometry, knobs, palette, pixel  # noqa: E402
from sfgfx import scene as scenes  # noqa: E402

SFGFX = HERE / 'sfgfx'
ROOT = HERE.parents[3]                      # the game's repository
TILES = ROOT / 'assets/gfx/tiles'
NOTES = ROOT / 'docs/design/art-notes'
ASKED = ROOT / '.workbench'                 # questions and their pictures; not in git
BODY_LIMIT = 20_000_000                     # bytes the page may send at once
REFERENCE = (1200, 1200)                    # largest pasted picture kept, px
# Part lists, in import order. They reload in place; any other file is the
# renderer itself, and a change there restarts the program.
LISTS = ('kit', 'props', 'units', 'buildings', 'brood')
PX = 1                                      # image px per art px: the browser enlarges
CLOSE = (256, 200)                          # close-up, art px
GAME = (256, 144)                           # game-size views, art px
CLOSE_SCALE = 1.6                           # art px per game px, as in sf.py
BIG_NOISE = 700                             # samples; sprites above are close-ups
CACHE_BYTES = 600e6                         # baked sprites kept in memory
TEAMS = ('blue', 'red')
DAMAGE = ('fine', 'hurt', 'critical')
TILE = 768                                  # width of a --shot picture's half
MOTION = 30                                 # pictures in one breath, when it moves
FILM = (0, .2, .33, .5)                     # moments of --film, in breaths
RULER = 10                                  # game px between ruler marks
PAPER, INK, FAINT = (8, 14, 9), (255, 189, 66), (127, 176, 136)


def git(*args):
    r = subprocess.run(['git', '-C', str(ROOT), *args], capture_output=True)
    if r.returncode:
        raise ValueError(f'git {args[0]}: {r.stderr.decode().strip()}')
    return r.stdout


def trace_parts():
    """Make every part remember the line of the unit's function that drew it."""
    plain = geometry.Sprite.add

    def add(self, *args, **kw):
        plain(self, *args, **kw)
        f, src = sys._getframe(1), None
        while f:
            path = Path(f.f_code.co_filename)
            if path.parent == SFGFX and path.name != 'geometry.py':
                src = f'{path.name}:{f.f_lineno}'
            f = f.f_back
        self.parts[-1]['src'] = src
    geometry.Sprite.add = add


class Library:
    """The part lists of one version: the working files, or those of a commit."""

    def __init__(self, package):
        self.mods = [importlib.import_module(f'{package}.{m}') for m in LISTS]

    def reload(self):
        for m in self.mods:
            importlib.reload(m)

    def pools(self):
        m = dict(zip(LISTS, self.mods))
        return {'Brood': m['brood'].BROOD, 'Units': m['units'].UNITS,
                'Buildings': m['buildings'].BUILDINGS,
                'Props': m['props'].PROPS,
                'Examples': {**m['units'].EXAMPLES,
                             **m['buildings'].EXAMPLES}}

    def find(self, key):
        """(pool name, pool) of a unit."""
        for name, pool in self.pools().items():
            if key in pool:
                return name, pool
        raise ValueError(f'There is no "{key}" in this version.')


def library_at(commit, folder):
    """Old part lists, with the current file for any that did not exist.

    They import as a package of their own, so both versions live side by side
    and today's renderer draws both.
    """
    name = 'sfgfx_' + commit
    for m in LISTS:
        sys.modules.pop(f'{name}.{m}', None)    # left by an earlier Studio
        path = (SFGFX / f'{m}.py').relative_to(ROOT)
        try:
            text = git('show', f'{commit}:{path}')
        except ValueError:
            continue
        (folder / name).mkdir(exist_ok=True)
        (folder / name / f'{m}.py').write_bytes(text)
    package = types.ModuleType(name)
    package.__path__ = [str(folder / name), str(SFGFX)]
    sys.modules[name] = package
    return Library(name)


exact_noise = bake.noise.__wrapped__


@lru_cache(maxsize=32)
def quick_noise(h, w, cell, seed, octaves=4):
    """bake.noise, except for close-ups, where it is made at half detail and in
    a few sizes only: a slider that makes the unit longer can then reuse it.
    Game-size sprites get the exact noise, so they look as exported."""
    if min(h, w) < BIG_NOISE:
        return exact_noise(h, w, cell, seed, octaves)
    n = math.ceil(max(h, w) / BIG_NOISE) * BIG_NOISE // 2
    if (n * 2, n * 2) != (h, w):
        return quick_noise(n * 2, n * 2, cell, seed, octaves)[:h, :w]
    half = exact_noise(n, n, cell / 2, seed, octaves)
    return half.repeat(2, 0).repeat(2, 1)


def fingerprint(sprite):
    """Same drawing, same value: what decides if a sprite is baked again."""
    h = hashlib.sha1()
    for p in sprite.parts:
        rest = {k: v for k, v in p.items() if k not in ('shape', 'src')}
        h.update(p['shape'].wkb + repr(sorted(rest.items())).encode())
    for i, line in sprite.lines:
        h.update(line.wkb + bytes(str(i), 'ascii'))
    h.update(repr((sprite.radius, sprite.pivot_z, sprite.rivets,
                   getattr(sprite, 'rim', None))).encode())
    return h.hexdigest()


class Studio:
    """Draws views. One at a time: callers hold `lock`."""

    def __init__(self):
        self.lock = threading.Lock()
        self.tmp = tempfile.TemporaryDirectory(prefix='workbench-')
        self.now = Library('sfgfx')
        self.old = {}
        self.baked = OrderedDict()
        self.stamp = self.stamps()
        self.stale = False
        scenes.pixels = self.pixels
        # The stock cache is sized for one run; sliders would fill the memory.
        for m in (bake, pixel, scenes):
            m.noise = quick_noise

    @staticmethod
    def stamps():
        files = [*SFGFX.glob('*.py'), Path(__file__).resolve()]
        return {p: p.stat().st_mtime_ns for p in files}

    def refresh(self):
        """Pick up edited files. Raises whatever is wrong with them."""
        stamp = self.stamps()
        changed = {p for p in stamp if stamp[p] != self.stamp.get(p)}
        for p in changed:
            compile(p.read_text(), str(p), 'exec')
        if any(p.stem not in LISTS for p in changed):
            print('The renderer changed: restarting.', flush=True)
            os.execv(sys.executable,
                     [sys.executable, __file__, *sys.argv[1:], '--no-browser'])
        if changed or self.stale:
            self.stamp, self.stale = stamp, True
            self.now.reload()
            self.stale = False

    def library(self, ref):
        if not ref:
            return self.now
        commit = git('rev-parse', '--verify', '--end-of-options',
                     ref + '^{commit}').decode().strip()
        if commit not in self.old:
            self.old[commit] = library_at(commit, Path(self.tmp.name))
        return self.old[commit]

    def pixels(self, fn, scale, seed):
        """Stands in for scene.pixels: remembers drawings, not functions."""
        sprite = fn()
        if not hasattr(sprite, 'print'):
            sprite.print = fingerprint(sprite)
        key = sprite.print, round(scale, 4), seed
        if key not in self.baked:
            self.baked[key] = pixel.Pixelizer(sprite, scale, seed)
        self.baked.move_to_end(key)

        def size(p):
            b = p.buf
            arrays = (b.mat, b.height, b.slope, b.ao, p.dirt, p.chips)
            return sum(a.nbytes for a in arrays)
        while (len(self.baked) > 1
               and sum(map(size, self.baked.values())) > CACHE_BYTES):
            self.baked.popitem(last=False)
        return sprite, self.baked[key]

    def draw(self, *args, **kw):
        """view() for the page: a dict with the picture as base64 PNG."""
        image, place, seen = self.view(*args, **kw)
        out = io.BytesIO()
        save_picture(image, out)
        return {'png': base64.b64encode(out.getvalue()).decode(),
                'place': place, 'knobs': seen}

    def view(self, key, view, ref='', team='blue', heading=0.0,
             ground='plain', damage=0, values=None, moments=None):
        """(picture, where the unit is on it or None, {knob: (value, lo, hi)})

        With moments (in breaths) and a unit that breathes, the picture is a
        list, one per moment.
        """
        lib = self.library(ref)
        pool_name, pool = lib.find(key)
        knobs.seen.clear()
        knobs.overrides.clear()
        knobs.overrides.update(values or {})
        try:
            sprites = {}

            def once(fn):       # a view draws a unit many times: build it once
                if fn and fn not in sprites:
                    built = fn()
                    sprites[fn] = lambda: built
                return fn and sprites[fn]
            entry = {k: (v[0], once(v[1]), once(v[2]), v[3])
                     for k, v in pool.items()
                     if k == key or view == 'lineup'
                     and (v[3] == 1) == (pool[key][3] == 1)}
            seen = {k: v for k, v in knobs.seen.items()
                    if k.startswith(key + '/')}
        finally:
            knobs.overrides.clear()
        prop = pool_name == 'Props'
        if view == 'close':
            sc, place = self.close(entry[key], team, heading, damage, prop)
        else:
            sc, place = self.field(entry, view, ground, damage, prop)
        if moments and any(item[5] is not None for item in sc.items):
            period = palette.BREATH[0]
            image = [scenes.image(a)
                     for a in sc.film([m * period for m in moments], PX)]
        else:
            image = scenes.image(sc.render(PX))
        return image, place, seen

    def measure(self, key, ref='', values=None):
        """The unit alone at game size, heading 0: colours and materials."""
        _, hull, top, _ = self.library(ref).find(key)[1][key]
        knobs.overrides.update(values or {})
        try:
            layers = [self.pixels(fn, pixel.ART, 5)[1].at(0)
                      for fn in (hull, top) if fn]
        finally:
            knobs.overrides.clear()
        n = max(p.n for p in layers)
        rgb, mat = np.zeros((n, n, 3)), np.zeros((n, n), int)
        for p in layers:
            q = scenes.place(mat.shape, p.n, n / 2, n / 2)[0]
            rgb[q][p.solid] = pixel.colour(p, 'blue')[0][p.solid]
            mat[q][p.solid] = p.mat[p.solid]
        return rgb, mat

    def close(self, entry, team, heading, damage, prop):
        _, hull, top, _ = entry
        w, h = CLOSE
        x0, y0, x1, y1 = checks.outline(hull, top).bounds
        scale = min(CLOSE_SCALE, .86 * w / (x1 - x0), .86 * h / (y1 - y0))
        mx, my, a = (x0 + x1) / 2, (y0 + y1) / 2, math.radians(heading)
        cx = w / 2 - (mx * math.cos(a) - my * math.sin(a)) * scale
        cy = h / 2 - (mx * math.sin(a) + my * math.cos(a)) * scale
        sc = scenes.Scene(w, h, scale, grid=False)
        sc.unit(hull, top, cx, cy, heading, None if prop else team, glow=.5,
                lamps=False, damage=damage)
        # Sprites are stamped on whole art px, so that is where the origin is.
        return sc, {'x': round(cx) * PX, 'y': round(cy) * PX,
                    'k': scale * PX, 'heading': heading}

    def field(self, entry, view, ground, damage, prop):
        w, h = GAME
        sc = scenes.Scene(w, h, grid=False)
        if ground != 'plain':
            if ground not in grounds():
                raise ValueError(f'There is no terrain tile "{ground}".')
            tile = np.array(Image.open(TILES / f'{ground}.png').convert('RGB'))
            sc.floor = tile[:h, :w] / 255
        reach = max(max(map(abs, checks.outline(e[1], e[2]).bounds))
                    for e in entry.values())
        cell = max(24, 2 * reach * pixel.ART + 6)
        cols, rows = max(1, int(w // cell)), max(1, int(h // cell))
        if view == 'lineup':
            cols = min(len(entry), max(cols, math.ceil(len(entry) / rows)))
            rows = math.ceil(len(entry) / cols)
        units = list(entry.values())
        for i in range(cols * rows):
            if view == 'lineup' and i >= len(units):
                break
            _, hull, top, heads = units[i % len(units)]
            a = 0 if heads == 1 else (i * 360 / (cols * rows) + 20) % 360
            sc.unit(hull, top, (i % cols + .5) * w / cols,
                    (i // cols + .5) * h / rows, a,
                    None if prop else TEAMS[(i + i // cols) % 2],
                    aim=a + 25 * (top is not None), glow=.36, lamps=False,
                    damage=damage)
        return sc, None

    def parts_at(self, key, *points):
        """What draws these points of the unit, one entry per source line:
        those under most points first, then the topmost."""
        _, hull, top, _ = self.now.find(key)[1][key]
        parts = [p for fn in (top, hull) if fn for p in reversed(fn().parts)]
        hits, mats = Counter(), {}
        for point in points:
            here = [p for p in parts if p['shape'].covers(Point(point))]
            hits.update(list(dict.fromkeys(p['src'] for p in here)))
            for p in here:
                mats.setdefault(p['src'], p['mat'])
        found = []
        for src, _ in hits.most_common(4):
            name, line = src.split(':')
            code = (SFGFX / name).read_text().splitlines()[int(line) - 1]
            found.append({'src': src, 'mat': mats[src], 'code': code.strip()})
        return found


def grounds():
    names = sorted(p.stem for p in TILES.glob('*.png'))
    return ['plain'] + [n for n in names if n not in ('scorch', 'boundary')]


def write(path, text):
    """Replace a file in one step, so a crash never leaves half of it."""
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + '.tmp')
    tmp.write_text(text)
    tmp.replace(path)


def save_knobs(values, folder=SFGFX):
    """Write slider values into the part lists, as the new defaults."""
    texts = {folder / f'{m}.py': (folder / f'{m}.py').read_text()
             for m in LISTS if (folder / f'{m}.py').exists()}
    for name, value in values.items():
        call = re.compile(r'(knob\(\s*([\'"])' + re.escape(name)
                          + r'\2\s*,\s*)(-?[\d.]+)')
        hits = [p for p, t in texts.items() for _ in call.finditer(t)]
        if len(hits) != 1:
            raise ValueError(f'knob "{name}" is written {len(hits)} times in '
                             'the part lists; it must be there once, with a '
                             'plain number as default.')
        number = f'{float(value):.4g}'
        texts[hits[0]] = call.sub(lambda m: m[1] + number, texts[hits[0]])
    for path, text in texts.items():
        ast.parse(text)
        if text != path.read_text():
            write(path, text)


def notes_path(key, folder=None):
    if not re.fullmatch(r'\w+', key):
        raise ValueError(f'"{key}" is not a unit name.')
    return (folder or NOTES) / f'{key}.json'


def knob_name(key, name, seen):
    full = name if '/' in name else f'{key}/{name}'
    if full not in seen:
        known = ', '.join(n.split('/')[1] for n in seen) or 'none yet'
        raise ValueError(f'{key} has no knob "{name}". It has: {known}. To '
                         f"add one, write knob('{key}/{name}', value, min, "
                         'max) in place of the number in the part list.')
    return full


def parse_set(key, text, seen):
    """'skull width=8,12' -> ('brute/skull width', [8.0, 12.0])"""
    name, _, numbers = text.partition('=')
    try:
        values = [float(v) for v in numbers.split(',')]
    except ValueError:
        raise ValueError(f'"{text}" should look like "skull width=12".')
    full = knob_name(key, name.strip(), seen)
    _, lo, hi = seen[full]
    for v in values:
        if not lo <= v <= hi:
            raise ValueError(f'{full} goes from {lo} to {hi}, not {v:g}. '
                             'Change the limits in the part list if needed.')
    return full, values


def save_picture(image, out):
    """One picture, or a list as an animated PNG that lasts one breath."""
    if isinstance(image, list):
        image[0].save(out, 'png', save_all=True, append_images=image[1:],
                      duration=palette.BREATH[0] * 1000 / len(image), loop=0)
    else:
        image.save(out, 'png')


def enlarged(image, width):
    k = width // image.width
    return image.resize((image.width * k, image.height * k), Image.NEAREST)


def rulers(image, place, zoom):
    """Marks every RULER game px (or a multiple, on big units) along the top (x) and left (y) edges."""
    d = ImageDraw.Draw(image)
    if place['heading'] % 360:      # the axes are not the picture's
        d.text((4, 4), 'no rulers: heading is not 0', fill=INK)
        return image
    k = place['k'] * zoom
    step = next(n for n in (RULER, RULER * 2, RULER * 5, RULER * 10)
                if n * k >= 30 or n == RULER * 10)
    for axis, size in enumerate(image.size):
        origin = place['xy'[axis]] * zoom
        first = math.ceil(-origin / k / step)
        for i in range(first, int((size - origin) / k / step) + 1):
            at = origin + i * step * k
            line = [(at, 0), (at, 8)] if axis == 0 else [(0, at), (8, at)]
            d.line(line, fill=INK)
            if 20 < at < size - 20:
                where = (at, 10) if axis == 0 else (11, at)
                d.text(where, str(i * step), fill=INK,
                       anchor='mt' if axis == 0 else 'lm')
    return image


def side_by_side(work, items):
    """[work(i) for i in items], each in a process of its own."""
    global _work
    _work = work                # forked processes see it; it can't be pickled
    with multiprocessing.get_context('fork').Pool(min(4, len(items))) as pool:
        return pool.map(_run, items)


def _run(item):
    return _work(item)


def tiles_of(studio, key, columns, view, options, across=2):
    """Close-up over game size for each (title, ref, values, moments): a
    picture, or a list of them if it moves."""
    width = TILE * 2 // across

    def draw(column):
        title, ref, values, moments = column
        close, place, _ = studio.view(key, 'close', ref, values=values,
                                      moments=moments, **options)
        field = studio.view(key, view, ref, values=values, moments=moments,
                            **options)[0]
        if isinstance(close, list):
            tiles = [joined(title, place, *pair) for pair in zip(close, field)]
            return tiles if len(tiles) > 1 else tiles[0]
        return joined(title, place, close, field)

    def joined(title, place, close, field):
        close = rulers(enlarged(close, width), place, width // close.width)
        field = enlarged(field, width)
        tile = Image.new('RGB', (width, close.height + field.height + 28),
                         PAPER)
        ImageDraw.Draw(tile).text((6, 6), title, fill=FAINT, font_size=14)
        tile.paste(close, (0, 24))
        tile.paste(field, (0, close.height + 28))
        return tile
    return side_by_side(draw, columns)


def sheet(tiles, across=2):
    width = tiles[0].width
    rows = math.ceil(len(tiles) / across)
    h = tiles[0].height + 8
    out = Image.new('RGB', (across * (width + 8) - 8, rows * h - 8), PAPER)
    for i, tile in enumerate(tiles):
        out.paste(tile, (i % across * (width + 8), i // across * h))
    return out


def describe(rgb, mat, other=None):
    """One line of numbers about measure()'s result."""
    solid = mat > 0
    ys, xs = np.nonzero(solid)
    share = {m: (mat == palette.ID[m]).sum() / solid.sum()
             for m in palette.MATERIALS}
    top = sorted(share.items(), key=lambda kv: -kv[1])[:6]
    text = (f'{np.ptp(xs) + 1} x {np.ptp(ys) + 1} art px; '
            + ', '.join(f'{m} {v:.0%}' for m, v in top if v >= .005))
    if other is not None:
        n = max(len(rgb), len(other[0]))
        a, b = np.zeros((n, n, 3)), np.zeros((n, n, 3))
        for big, small in ((a, rgb), (b, other[0])):
            big[scenes.place(big.shape, len(small), n / 2, n / 2)[0]] = small
        changed = (np.abs(a - b).max(2) > 1e-6).sum() / solid.sum()
        text += f'; {changed:.0%} of its pixels differ from before'
    return text


def report(a):
    """The agent commands about the drawing: --shot, --set, --at..."""
    trace_parts()
    studio = Studio()
    key = a.key
    _, hull, top, _ = studio.now.find(key)[1][key]
    hull(), top and top()
    seen = {k: v for k, v in knobs.seen.items() if k.startswith(key + '/')}
    values = {}
    for text in a.set:
        name, numbers = parse_set(key, text, seen)
        if len(numbers) != 1:
            raise ValueError('--set takes one value; --sweep takes several.')
        values[name] = numbers[0]
    if a.save and not values:
        raise ValueError('--save needs at least one --set.')
    if a.at:
        try:
            x, y = map(float, a.at.split(','))
        except ValueError:
            raise ValueError('--at takes a spot as X,Y, for example 25,-4.')
        for p in studio.parts_at(key, (x, y)) or [None]:
            print(f'{p["src"]}  {p["mat"]}  {p["code"]}' if p
                  else 'Nothing is drawn there.')
    if a.shot or a.ask and not a.picture:
        options = {'team': a.team, 'heading': a.heading, 'ground': a.ground,
                   'damage': DAMAGE.index(a.damage)}
        view = 'lineup' if a.lineup else 'game'
        # The owner sees it move; an agent gets one still, or --film.
        moving = [i / MOTION for i in range(MOTION)] if a.ask else None
        tried = ', '.join(f'{k.split("/")[1]} = {v:g}'
                          for k, v in values.items())
        if a.sweep:
            name, numbers = parse_set(key, a.sweep, seen)
            short = name.split('/')[1]
            columns = [(f'{short} = {v:g}', '', {**values, name: v}, moving)
                       for v in numbers]
            across = min(3, max(2, len(columns)))
            for title, _, v, _ in columns:
                print(f'{title}: {describe(*studio.measure(key, "", v))}')
        else:
            columns = [(f'before: {a.before}', a.before, {}, moving),
                       ('now' + (f', trying {tried}' if tried else ''), '',
                        values, moving)]
            try:
                old = studio.measure(key, a.before)
            except ValueError as e:         # a unit newer than that commit
                if not str(e).startswith('There is no'):
                    raise
                old, columns = None, columns[1:]
                print(f'Not in {a.before}: showing only the current version.')
            across = 2
            if old:
                print('before:', describe(*old))
            print('now:', describe(*studio.measure(key, '', values), old))
            if a.film:
                if not hull().breathes:
                    raise ValueError(f'The glow of {key} does not move.')
                columns = [(f'now, {m:.0%} of a breath', '', values, [m])
                           for m in FILM]
        tiles = tiles_of(studio, key, columns, view, options, across)
        if a.shot:
            a.shot.parent.mkdir(parents=True, exist_ok=True)
            sheet(tiles, across).save(a.shot)
            print('picture:', a.shot)
        if a.ask:
            ask(key, a.ask, [(title, v, tile) for (title, _, v, _), tile
                             in zip(columns, tiles)])
        for name, (v, lo, hi) in seen.items():
            print(f'knob: {name.split("/")[1]} = {v:g} ({lo:g} to {hi:g})')
        waiting = sum(not n['done'] for n in load_notes(key))
        if waiting:
            print(f'{waiting} open notes: --notes {key}')
    if a.save:
        save_knobs(values)
        print('Saved to the part list:', ', '.join(values))


def load_notes(key, folder=None):
    path = notes_path(key, folder)
    return json.loads(path.read_text()) if path.exists() else []


def save_notes(key, notes, folder=None):
    write(notes_path(key, folder),
          json.dumps(notes, indent=1, ensure_ascii=False) + '\n')


def picture_from(data):
    """A picture sent by the page (base64), checked and made small enough."""
    try:
        image = Image.open(io.BytesIO(base64.b64decode(data))).convert('RGB')
    except (OSError, ValueError):
        raise ValueError('That is not a picture this program can read.')
    image.thumbnail(REFERENCE)
    return image


def add_note(studio, q, folder=None):
    """Store what the owner sent: text plus any of a spot, strokes (lists of
    points, unit coordinates), slider values and a reference picture."""
    folder = folder or NOTES
    key, notes = q['key'], load_notes(q['key'], folder)
    number = max((n['id'] for n in notes), default=0) + 1
    x, y = q.get('x'), q.get('y')
    strokes, values = q.get('strokes', []), q.get('values', {})
    points = [p for s in strokes for p in s[::max(1, len(s) // 12)]]
    if x is not None:
        points.append((x, y))
    note = {'id': number, 'date': date.today().isoformat(),
            'commit': git('describe', '--always', '--dirty').decode().strip(),
            'x': x, 'y': y, 'text': q.get('text', ''), 'done': False,
            'parts': studio.parts_at(key, *points) if points else [],
            'strokes': strokes, 'values': values}
    folder.mkdir(parents=True, exist_ok=True)
    if q.get('reference'):
        note['reference'] = f'{key}-{number}-reference.png'
        picture_from(q['reference']).save(folder / note['reference'])
    if points or values:            # what the owner saw, before it changes
        close, place, _ = studio.view(key, 'close', team=q.get('team', 'blue'),
                                      values=values)
        zoom = TILE // close.width
        close = rulers(enlarged(close, TILE), place, zoom)
        d, k = ImageDraw.Draw(close), place['k'] * zoom

        def at(p):
            return place['x'] * zoom + p[0] * k, place['y'] * zoom + p[1] * k
        for s in strokes:
            d.line([at(p) for p in s], fill=(255, 80, 200), width=4)
        if x is not None:
            d.circle(at((x, y)), 9, outline=(255, 80, 200), width=4)
        note['picture'] = f'{key}-{number}.png'
        close.save(folder / note['picture'])
    save_notes(key, notes + [note], folder)
    return notes + [note]


def load_read():
    """What an agent has been shown: {'notes': ['brute 2'], 'answers': [1]}.
    Kept between commands, so nothing is missed while none is running."""
    path = ASKED / 'read.json'
    if not path.exists():
        return {'notes': [], 'answers': []}
    return json.loads(path.read_text())


def save_read(read):
    write(ASKED / 'read.json', json.dumps(read) + '\n')
    write(ASKED / '.gitignore', '*\n')


def note_name(key, note):
    return f'{key} {note["id"]}'


def tell_news():
    """Print the notes and answers no command has printed yet. True if any."""
    read, found = load_read(), False
    for q in load_questions():
        if q['answer'] and q['id'] not in read['answers']:
            print_answer(q)
            read['answers'].append(q['id'])
            found = True
    for path in sorted(NOTES.glob('*.json')):
        key = path.stem
        for n in load_notes(key):
            if not n['done'] and note_name(key, n) not in read['notes']:
                print_note(key, n)
                read['notes'].append(note_name(key, n))
                found = True
    if found:
        sys.stdout.flush()      # printed first: better twice than never
        save_read(read)
    return found


def notes_for_page(key):
    """The unit's notes, each with whether an agent has read it."""
    read = load_read()['notes']
    return [{**n, 'read': note_name(key, n) in read} for n in load_notes(key)]


def reply_to(key, number, text):
    """Answer a note; the owner sees it under the note on the page."""
    notes = load_notes(key)
    found = [n for n in notes if n['id'] == number]
    if not found:
        raise ValueError(f'{key} has no note #{number}.')
    found[0]['reply'] = text
    save_notes(key, notes)
    print(f'The owner sees it under {key} #{number}.')


def load_questions():
    path = ASKED / 'questions.json'
    return json.loads(path.read_text()) if path.exists() else []


def save_questions(questions):
    write(ASKED / 'questions.json', json.dumps(questions, indent=1) + '\n')
    write(ASKED / '.gitignore', '*\n')


def ask(key, text, options):
    """Put a question on the page. options: [(title, knob values, picture)]"""
    questions = load_questions()
    number = max((q['id'] for q in questions), default=0) + 1
    ASKED.mkdir(exist_ok=True)
    listed = []
    for i, (title, values, picture) in enumerate(options):
        name = f'question-{number}-{i}.png'
        if getattr(picture, 'is_animated', False):
            picture.save(ASKED / name, save_all=True)
        else:
            save_picture(picture, ASKED / name)
        listed.append({'title': title, 'values': values, 'picture': name})
    save_questions(questions + [{'id': number, 'key': key, 'text': text,
                                 'options': listed, 'answer': None}])
    print(f'Question {number} is on the page.', flush=True)


def print_answer(q):
    if not q['answer']:
        return print(f'question {q["id"]} ({q["key"]}), no answer yet: '
                     f'{q["text"]}')
    choice, text = q['answer']['choice'], q['answer']['text']
    print(f'question {q["id"]} ({q["key"]}): {q["text"]}')
    print('    answer:', 'none of them' if choice is None
          else q['options'][choice]['title'], f'- {text}' if text else '')
    if choice is not None:
        for name, v in q['options'][choice]['values'].items():
            print(f'    to keep it: --set {name.split("/")[1]!r}={v:g} --save')


def wait(port):
    """Block until there is an answer or a note no command has printed yet.
    One that came in before this started ends it at once."""
    if tell_news():
        return
    try:
        socket.create_connection(('127.0.0.1', port), 1).close()
    except OSError:
        print('The page is not running, so nobody can answer. Start it in '
              'another process: workbench.py KEY', flush=True)
    while not tell_news():
        time.sleep(1)


def print_notes(key):
    """All questions and open notes of a unit (or of all), read before or not."""
    read = load_read()
    for q in load_questions():
        if key in (None, q['key']):
            print_answer(q)
            if q['answer'] and q['id'] not in read['answers']:
                read['answers'].append(q['id'])
    for k in [key] if key else sorted(p.stem for p in NOTES.glob('*.json')):
        for n in load_notes(k):
            if not n['done']:
                print_note(k, n)
                if note_name(k, n) not in read['notes']:
                    read['notes'].append(note_name(k, n))
    save_read(read)


def print_note(key, n):
    at = '' if n['x'] is None else f' at ({n["x"]}, {n["y"]})'
    print(f'note {key} #{n["id"]} {n["date"]} on {n["commit"]}{at}: '
          f'{n["text"]}')
    for p in n['parts']:
        print(f'    {p["src"]}  {p["mat"]}  {p["code"]}')
    for name, v in n.get('values', {}).items():
        print(f'    with {name} = {v:g}')
    for kind in ('picture', 'reference'):
        if kind in n:
            print(f'    {kind}: {NOTES / n[kind]}')
    if n.get('reply'):
        print(f'    replied: {n["reply"]}')


class Handler(BaseHTTPRequestHandler):
    studio = None

    def log_message(self, *args):
        pass

    def reply(self, body, kind='application/json', status=200):
        if kind == 'application/json':
            body = json.dumps(body).encode()
        self.send_response(status)
        self.send_header('Content-Type', kind)
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Cache-Control', 'no-store')
        self.end_headers()
        self.wfile.write(body)

    def handle_request(self, action):
        # Saving rewrites source files, so only this page may ask for it.
        port = self.server.server_address[1]
        hosts = [f'127.0.0.1:{port}', f'localhost:{port}']
        origin = self.headers.get('Origin')
        if (self.headers.get('Host') not in hosts
                or origin and origin not in [f'http://{h}' for h in hosts]):
            return self.reply({'error': 'Open the page at http://' + hosts[0]},
                              status=403)
        try:
            action()
        except BrokenPipeError:
            pass
        except Exception as e:      # shown on the page; the server stays up
            known = isinstance(e, ValueError)
            self.reply({'error': str(e) if known else traceback.format_exc()},
                       status=400)

    def do_GET(self):
        self.handle_request(self.get)

    def do_POST(self):
        self.handle_request(self.post)

    def get(self):
        url = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(url.query).items()}
        st = self.studio
        if url.path == '/':
            page = (HERE / 'workbench.html').read_bytes()
            self.reply(page, 'text/html; charset=utf-8')
        elif url.path == '/version':
            head = git('rev-parse', 'HEAD')     # "last commit" moves with it
            self.reply(str(hash((head, frozenset(st.stamps().items())))))
        elif url.path == '/setup':
            lists = [str((SFGFX / f'{m}.py').relative_to(ROOT)) for m in LISTS]
            log = git('log', '-20', '--format=%h%x09%ad %s', '--date=short',
                      '--', *lists).decode().splitlines()
            with st.lock:
                pools = {n: {k: v[0] for k, v in p.items()}
                         for n, p in st.now.pools().items()}
            self.reply({'pools': pools, 'start': self.server.start,
                        'commits': [c.split('\t', 1) for c in log],
                        'grounds': grounds(), 'damage': DAMAGE})
        elif url.path == '/frame':
            with st.lock:
                began = time.perf_counter()
                st.refresh()
                out = st.draw(q['key'], q['view'], q.get('ref', ''),
                              q.get('team', 'blue'),
                              float(q.get('heading', 0)),
                              q.get('ground', 'plain'),
                              int(q.get('damage', 0)),
                              json.loads(q.get('knobs', '{}')),
                              [i / MOTION for i in range(MOTION)]
                              if q.get('motion') else None)
                out['ms'] = round((time.perf_counter() - began) * 1000)
            self.reply(out)
        elif url.path == '/notes':
            self.reply(notes_for_page(q['key']))
        elif url.path == '/questions':
            self.reply([x for x in load_questions() if not x['answer']])
        elif url.path == '/picture':
            if not re.fullmatch(r'[\w-]+\.png', q['name']):
                raise ValueError('That is not a picture name.')
            folder = ASKED if q['name'].startswith('question-') else NOTES
            self.reply((folder / q['name']).read_bytes(), 'image/png')
        else:
            self.reply({'error': 'Not found'}, status=404)

    def post(self):
        size = int(self.headers.get('Content-Length', 0))
        if size > BODY_LIMIT:
            self.close_connection = True
            raise ValueError('That is too large: 20 MB at most.')
        q = json.loads(self.rfile.read(size))
        st = self.studio
        with st.lock:
            if self.path == '/save':
                save_knobs(q['values'])
                self.reply({})
            elif self.path == '/note':
                st.refresh()
                add_note(st, q)
                self.reply(notes_for_page(q['key']))
            elif self.path == '/answer':
                questions = load_questions()
                for x in questions:
                    if x['id'] == q['id']:
                        x['answer'] = {'choice': q['choice'],
                                       'text': q['text']}
                save_questions(questions)
                self.reply({})
            elif self.path == '/done':
                notes = load_notes(q['key'])
                for n in notes:
                    if n['id'] == q['id']:
                        n['done'] = q['done']
                        if not q['done']:       # opened again: news
                            read = load_read()
                            name = note_name(q['key'], n)
                            read['notes'] = [r for r in read['notes']
                                             if r != name]
                            save_read(read)
                save_notes(q['key'], notes)
                self.reply(notes_for_page(q['key']))
            else:
                self.reply({'error': 'Not found'}, status=404)


def main():
    ap = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('key', nargs='?', help='unit to open (default: brute)')
    ap.add_argument('--notes', action='store_true',
                    help='print the open review notes and stop')
    shot = ap.add_argument_group('agent commands')
    shot.add_argument('--shot', type=Path, metavar='PNG',
                      help='write one picture, before and now, and stop')
    shot.add_argument('--set', action='append', default=[],
                      metavar='KNOB=VALUE', help='try a value; repeatable')
    shot.add_argument('--sweep', metavar='KNOB=A,B,C',
                      help='with --shot: one tile per value instead of before')
    shot.add_argument('--save', action='store_true',
                      help='write the --set values into the part list')
    shot.add_argument('--at', metavar='X,Y',
                      help='print the source lines that draw a spot')
    shot.add_argument('--ask', metavar='QUESTION',
                      help='show the pictures on the page for the owner to '
                      'pick one: a --sweep, a --set, or --picture files')
    shot.add_argument('--picture', type=Path, action='append', default=[],
                      metavar='PNG', help='with --ask: an option; repeatable')
    shot.add_argument('--wait', action='store_true',
                      help='stop when the owner answers or leaves a note')
    shot.add_argument('--film', action='store_true',
                      help='with --shot: moments of a breath, for units whose '
                      'glow moves')
    shot.add_argument('--reply', nargs=2, metavar=('NOTE', 'TEXT'),
                      help='answer a note of this unit on the page')
    shot.add_argument('--before', default='HEAD', metavar='COMMIT')
    shot.add_argument('--lineup', action='store_true',
                      help='game size next to its relatives')
    shot.add_argument('--team', choices=TEAMS, default='blue')
    shot.add_argument('--heading', type=float, default=0)
    shot.add_argument('--damage', choices=DAMAGE, default='fine')
    shot.add_argument('--ground', choices=grounds(), default='plain')
    ap.add_argument('--port', type=int, default=8017)
    ap.add_argument('--no-browser', action='store_true',
                    help='do not open the page')
    args = sys.argv[1:]
    if '--at' in args[:-1]:         # argparse takes "-3,2" for an option
        i = args.index('--at')
        args[i:i + 2] = [f'--at={args[i + 1]}']
    a = ap.parse_args(args)
    if a.notes:
        print_notes(a.key)
        tell_news()
        return None
    if a.shot or a.set or a.sweep or a.save or a.at or a.ask or a.wait \
            or a.reply:
        if not a.key and not a.wait:
            sys.exit('Say which unit, for example: workbench.py brute --shot '
                     'a.png')
        if a.film and (not a.shot or a.sweep or a.ask):
            sys.exit('--film goes with --shot, without --sweep or --ask.')
        if (a.sweep and not (a.shot or a.ask)
                or a.set and not (a.shot or a.save or a.ask)):
            sys.exit('Add --shot FILE.png to see it.')
        try:
            if a.ask and a.picture:
                missing = [str(p) for p in a.picture if not p.is_file()]
                if missing:
                    raise ValueError('No such file: ' + ', '.join(missing))
                ask(a.key, a.ask, [(p.stem, {}, Image.open(p))
                                   for p in a.picture])
            elif a.ask and not a.sweep and not a.set:
                raise ValueError('--ask needs pictures to choose from: '
                                 '--sweep, --set or --picture.')
            if a.shot or a.set or a.sweep or a.at:
                report(a)
            if a.reply:
                if not a.reply[0].isdigit():
                    raise ValueError("--reply takes a note's number and a "
                                     "text: --reply 2 'Built'.")
                reply_to(a.key, int(a.reply[0]), a.reply[1])
            if a.wait:
                wait(a.port)
            else:
                tell_news()
            return None
        except ValueError as e:
            sys.exit(str(e))
    trace_parts()
    Handler.studio = Studio()
    start = a.key or 'brute'
    try:
        Handler.studio.now.find(start)
        server = ThreadingHTTPServer(('127.0.0.1', a.port), Handler)
    except ValueError as e:
        sys.exit(str(e))
    except OSError as e:
        sys.exit(f'Port {a.port}: {e.strerror}. Try --port {a.port + 1}')
    server.start = start
    url = f'http://127.0.0.1:{a.port}'
    print(f'Workbench at {url} (Ctrl+C stops it)', flush=True)
    if not a.no_browser:
        webbrowser.open(url)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == '__main__':
    sys.exit(main())
