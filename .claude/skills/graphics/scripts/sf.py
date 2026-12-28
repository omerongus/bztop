#!/usr/bin/env python3
# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "scipy", "pillow", "shapely>=2.1"]
# ///
"""SCRAPFRONT graphics tool.

  sf.py list                          everything that can be drawn
  sf.py card KEY [-o FILE]            review card: close-up, both teams at game size, flat outline
  sf.py sheet [KEY ...] [-o FILE]     everything (or the given keys) side by side
  sf.py battle [-o FILE]              a fight, under the top-down screen effect
  sf.py base [-o FILE]                a base under attack, with every building
  sf.py demo [-o FILE.gif]            short animated fight showing the effects
  sf.py icon_sheet [-o FILE]          HUD icons in every state
  sf.py check [KEY ...]               measure ships and buildings against the rules
  sf.py export [KEY ...] -o DIR       game sprites: PNG sheets + JSON, per team
  sf.py effects -o DIR                animated effects: PNG sheets + JSON
  sf.py icons -o DIR                  HUD icons
  sf.py model [KEY ...] -o DIR        first-person models: OBJ + MTL, per team
  sf.py camera KEY [--team T] [-o F]  smooth render for target camera, briefings, unit cards

Needs: numpy, scipy, pillow, shapely 2.1+. `uv run sf.py ...` brings them.
To change a drawing and see it live: workbench.py.
"""
import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).parent))
from sfgfx import bursts, checks, effects, icons, mesh, smooth  # noqa: E402
from sfgfx.buildings import BUILDINGS, EXAMPLES as MORE_EXAMPLES  # noqa: E402
from sfgfx.palette import BREATH  # noqa: E402
from sfgfx.pixel import ART, Pixelizer, frame, scan_frame  # noqa: E402
from sfgfx.props import PROPS, rock, scrap, wreck  # noqa: E402
from sfgfx.scene import Scene, image  # noqa: E402
from sfgfx.brood import BROOD  # noqa: E402
from sfgfx.units import EXAMPLES, UNITS  # noqa: E402

EXAMPLES = {**EXAMPLES, **MORE_EXAMPLES, **BROOD}
STATIC = {**BUILDINGS, **MORE_EXAMPLES}
ALL = {**UNITS, **EXAMPLES, **BUILDINGS, **PROPS}
GAME = {**UNITS, **BUILDINGS, **PROPS}              # what export writes by default
FONTS = Path(__file__).parent.parent / 'assets' / 'fonts'
AMBER, TEXT, DIM, BACK, PHOSPHOR = (255, 189, 66), (194, 247, 199), (115, 166, 125), (8, 14, 9), (115, 255, 143)


def font(name, size):
    try:
        return ImageFont.truetype(str(FONTS / name), size)
    except OSError:
        return ImageFont.load_default(size)


def pick(keys, pool):
    bad = [k for k in keys if k not in ALL]
    if bad:
        sys.exit(f"Unknown: {', '.join(bad)}. Try: sf.py list")
    return {k: ALL[k] for k in keys} if keys else pool


def is_prop(key):
    return key in PROPS


def closeup(key, w, h, team='blue', glow=.5, scale=None):
    """Art-pixel close-up that fits w x h screen px."""
    _, hull, top, _ = ALL[key]
    x0, y0, x1, y1 = checks.outline(hull, top).bounds
    px = 3
    s = scale or min(1.6, .80 * w / px / (x1 - x0), .78 * h / px / (y1 - y0))
    sc = Scene(w // px, h // px, s, grid=False)
    sc.unit(hull, top, w / px / 2 - (x0 + x1) / 2 * s, h / px / 2 - (y0 + y1) / 2 * s, 0, None if is_prop(key) else team,
            glow=glow, lamps=False, height=3 if is_prop(key) else 8)
    return image(effects.tired_tube(sc.render(px), .45, px, 0))


def card(key, out):
    name, hull, top, heads = ALL[key]
    im = Image.new('RGB', (1500, 700), BACK)
    d = ImageDraw.Draw(im)
    d.text((20, 30), name.upper(), font=font('cond.ttf', 36), fill=AMBER, anchor='lm')
    im.paste(closeup(key, 810, 630), (20, 60))
    x0, y0, x1, y1 = checks.outline(hull, top).bounds
    r = max(abs(v) for v in (x0, y0, x1, y1)) * ART
    cell = int(max(36, 2 * r + 6))
    cols, rows = max(1, 213 // cell), max(1, 120 // cell)
    sc = Scene(213, 120, grid=False)
    for i in range(cols * rows):
        a = 0 if heads == 1 else (i * 360 / (cols * rows) + 20) % 360
        sc.unit(hull, top, (i % cols + .5) * 213 / cols, (i // cols + .5) * 120 / rows, a,
                None if is_prop(key) else ('blue', 'red')[i % 2], aim=a + 25 * (top is not None), glow=.36, lamps=False)
    d.text((850, 44), 'game size', font=font('mono.ttf', 18), fill=DIM, anchor='lm')
    im.paste(image(effects.tired_tube(sc.render(3), 1, 3, 0)), (850, 60))
    d.text((850, 446), 'outline only: can you still name its job?', font=font('mono.ttf', 18), fill=DIM, anchor='lm')
    g = checks.outline(hull, top)
    s = min(2.4, 300 / (x1 - x0), 210 / (y1 - y0))
    for p in getattr(g, 'geoms', [g]):
        d.polygon([(1150 + (x - (x0 + x1) / 2) * s, 575 + (y - (y0 + y1) / 2) * s) for x, y in p.exterior.coords], fill=PHOSPHOR)
    im.save(out)


def sheet(items, out):
    cols = min(5, len(items))
    rows = math.ceil(len(items) / cols)
    im = Image.new('RGB', (cols * 384, rows * 384), BACK)
    d = ImageDraw.Draw(im)
    for i, (key, v) in enumerate(items.items()):
        x, y = i % cols * 384, i // cols * 384
        d.text((x + 12, y + 24), v[0].upper(), font=font('cond.ttf', 26), fill=AMBER, anchor='lm')
        im.paste(closeup(key, 384, 330, ('blue', 'red')[i % 2]), (x, y + 48))
    im.save(out)


def battle(out):
    k, sc = ART, Scene(640, 360)
    for s, r, x, y in ((1, 44, 312, 104), (2, 34, 382, 78), (3, 26, 246, 78), (4, 52, 960, 560), (5, 32, 1040, 520), (6, 30, 640, 578), (8, 24, 700, 92)):
        sc.add(lambda s=s, r=r: rock(s, r), x * k, y * k, height=r * .13)
    sc.add(wreck, 846 * k, 168 * k, 50, height=1)
    sc.pool(846 * k, 168 * k, 52 * k, 'warm', .9)
    for s, r, x, y in ((1, 21, 604, 322), (2, 17, 648, 356), (3, 15, 590, 372), (4, 18, 652, 300), (6, 13, 700, 330)):
        sc.add(lambda s=s, r=r: scrap(s, r), x * k, y * k, height=2.5)
        sc.pool(x * k, y * k, r * 2.1 * k, 'warm', .6)
    sc.unit(BUILDINGS['foundry'][1], None, 214 * k, 372 * k, 0, 'blue', lamps=False, glow=.5)
    sc.unit(*BUILDINGS['gun_tower'][1:3], 418 * k, 160 * k, 0, 'blue', aim=10, height=3)
    fleet = [('blue', [('harvester', 540, 356, -12), ('constructor', 372, 338, -35), ('artillery', 396, 470, -14), ('heavy', 560, 470, -8),
                       ('heavy', 748, 232, -6), ('light', 660, 180, 10), ('rocket', 672, 430, -20), ('assault', 832, 330, 4),
                       ('scout', 792, 470, -30), ('sentry', 520, 236, 30), ('pilot', 716, 520, -60)]),
             ('red', [('heavy', 988, 190, 172), ('light', 952, 430, 200), ('assault', 1010, 322, 184), ('scout', 900, 120, 165),
                      ('rocket', 1088, 250, 180), ('artillery', 1092, 410, 176), ('harvester', 1070, 90, 150), ('pilot', 905, 250, 190)])]
    for team, units in fleet:
        for key, x, y, a in units:
            _, hull, top, _ = UNITS[key]
            sc.unit(hull, top, x * k, y * k, a, team, aim=a - 5, seed=5 + x % 17)
    a = math.radians(-11)
    sc.muzzle((748 + 48 * math.cos(a)) * k, (232 + 48 * math.sin(a)) * k)
    image(effects.tired_tube(sc.render(3))).save(out)


def base(out):
    k, sc = ART, Scene(640, 360, seed=31)
    for s, r, x, y in ((4, 46, 66, 70), (2, 30, 120, 40), (6, 34, 700, 610), (3, 24, 930, 40), (5, 30, 1120, 330)):
        sc.add(lambda s=s, r=r: rock(s, r), x * k, y * k, height=r * .13)
    for s, r, x, y in ((1, 21, 690, 352), (4, 18, 728, 318), (6, 13, 742, 372)):
        sc.add(lambda s=s, r=r: scrap(s, r), x * k, y * k, height=2.5)
        sc.pool(x * k, y * k, r * 2.1 * k, 'warm', .6)
    plan = [('foundry', 330, 330, -24, 'blue'), ('factory', 440, 520, 14, 'blue'), ('scrap_silo', 250, 168, 0, 'blue'), ('tech_center', 180, 480, 0, 'blue'),
            ('repair_depot', 470, 160, 0, 'blue'), ('gun_tower', 660, 120, 0, 'blue'), ('gun_tower', 690, 500, 0, 'blue'),
            ('mine', 850, 250, 0, 'blue'), ('mine', 878, 300, 0, 'blue'), ('mine', 852, 352, 0, 'blue'),
            ('foundry_packed', 1040, 500, 196, 'red'), ('factory_packed', 1040, 150, 168, 'red')]
    for key, x, y, a, team in plan:
        _, hull, top, _ = BUILDINGS[key]
        sc.unit(hull, top, x * k, y * k, a, team, aim=12 if y < 300 else -14, height=9 if 'packed' in key else 1.5 if key == 'mine' else 4)
    for key, x, y, a, team in (('heavy', 476, 160, 0, 'blue'), ('harvester', 628, 350, 4, 'blue'), ('constructor', 300, 600, -30, 'blue'), ('light', 590, 520, -6, 'blue'),
                               ('assault', 770, 200, 8, 'blue'), ('pilot', 590, 250, 40, 'blue'), ('scout', 930, 400, 186, 'red'), ('heavy', 884, 486, 190, 'red'),
                               ('light', 920, 170, 176, 'red'), ('rocket', 1060, 300, 182, 'red')):
        _, hull, top, _ = UNITS[key]
        sc.unit(hull, top, x * k, y * k, a, team, aim=a - 4, seed=5 + x % 17)
    image(effects.tired_tube(sc.render(3))).save(out)


def demo(out):
    """Four seconds of fighting at 12 frames a second."""
    fps, k = 12, ART
    play = {key: bursts.frames(key) for key in bursts.BURSTS if 'muzzle' not in key}
    movie = []

    def once(sc, key, i, start, x, y, under=False):
        n = int((i - start) * bursts.BURSTS[key][4] / fps)
        if i >= start and n < len(play[key]):
            sc.burst(play[key][n], x, y, under)

    def loop(sc, key, i, x, y, under=False):
        sc.burst(play[key][int(i * bursts.BURSTS[key][4] / fps) % len(play[key])], x, y, under)

    def flash(sc, key, i, start, x, y, angle):
        n = i - start
        if 0 <= n < bursts.BURSTS[key][3]:
            sc.burst(bursts.frames(key, angle)[n], x, y)
            sc.pool(x, y, 34 if key == 'muzzle_cannon' else 14, 'warm', (1.4, .7, .2)[n])
    u = {key: v[1:3] for key, v in UNITS.items()}
    for i in range(4 * fps):
        sc = Scene(240, 135, seed=77)
        sc.add(lambda: rock(2, 30), 222, 118, height=4)
        sc.add(wreck, 128, 112, 40, height=1)
        sc.pool(126, 112, 30, 'warm', .7 + .15 * (i % 3))
        # heavy tank trades shells with a light tank, which gets worse and then blows up
        hx = 50 + i * .22
        sc.unit(*u['heavy'], hx, 76, -8, 'blue', aim=-12)
        loop(sc, 'dust', i, hx, 78, True)
        a, boom = math.radians(-12), 31
        mx, my = hx + 27 * math.cos(a), 76 + 27 * math.sin(a)
        tx, ty = 184, 50
        if i < boom + 3:
            sc.unit(*u['light'], tx, ty, 172, 'red', aim=168, damage=0 if i < 9 else 1 if i < 20 else 2)
            loop(sc, 'dust', i + 3, tx, ty + 2, True)
        if 20 <= i < boom + 2:
            loop(sc, 'fire', i, tx + 3, ty - 2)
        if i >= boom + 3:
            sc.add(wreck, tx, ty, 160, height=1)
            loop(sc, 'fire', i, tx - 3, ty)
            sc.pool(tx, ty, 28, 'warm', .8)
        for start in (3, 14, 25):
            flash(sc, 'muzzle_cannon', i, start, mx, my, a)
            t = (i - start - 1) / 4
            if 0 <= t < 1:
                sc.add(PROPS['shell'][1], mx + (tx - mx) * t, my + (ty - my) * t, -12, height=0)
        for start in (8, 19):
            once(sc, 'hit', i, start, tx - 8, ty + 3)
        once(sc, 'explosion_large', i, boom, tx, ty)
        if boom <= i < boom + 7:
            sc.pool(tx, ty, 78, 'warm', 1.9 - (i - boom) * .27)
        # rocket tank fires past it at a gun tower
        sc.unit(*BUILDINGS['gun_tower'][1:3], 216, 25, 0, 'red', aim=180, height=3, damage=0 if i < 19 else 1 if i < 25 else 2)
        sc.unit(*u['rocket'], 42, 26, 4, 'blue', aim=0)
        loop(sc, 'dust', i + 5, 42, 28, True)
        for start, y in ((6, 24), (12, 28), (34, 24)):
            t = (i - start) / 13
            for q in range(20):                     # uneven spacing and turned puffs, or the trail looks like beads
                n = int((i - start - q * .65) * bursts.BURSTS['smoke'][4] / fps)
                if 0 <= n < len(play['smoke']):
                    puff = [np.rot90(f, (q * 7 + start) % 4) for f in play['smoke'][n]]
                    sc.burst(puff, 56 + q * 7.8 + (q * 37 % 5 - 2), y - 2 + (q * 53 % 7 - 3) * .7)
            if 0 <= t < 1:
                sc.add(PROPS['rocket_shot'][1], 58 + 148 * t, y - 2, 0, height=5)
                sc.pool(52 + 148 * t, y - 2, 14, 'warm', .8)
            once(sc, 'explosion_small', i, start + 13, 206, y - 2)
        # sentry machine-guns a pilot, constructor welds, harvest blip
        sc.unit(*u['sentry'], 34, 116, 0, 'blue', aim=-4)
        if i % 12 < 7:
            flash(sc, 'muzzle_gun', i, i - i % 2, 47, 115 + 2 * (i % 4 > 1), math.radians(-4))
            sc.add(PROPS['bullet'][1], 58 + (i * 17) % 46, 114 - (i * 17 % 46) * .07, -4, height=0)
        loop(sc, 'fire', i, 125, 112)
        sc.unit(*u['constructor'], 168, 104, 200, 'blue', lamps=False)
        c = math.radians(227)
        loop(sc, 'sparks', i, 168 + 30 * math.cos(c), 104 + 30 * math.sin(c))
        once(sc, 'pickup', i, 40, 100, 60)
        movie.append(image(effects.tired_tube(sc.render(3), .7, 3, .5)))
    w, h = movie[0].size
    swatch = Image.new('RGB', (w, h * 4))
    for j, i in enumerate((5, 22, 34, 41)):         # one palette for all frames, or the colours flicker
        swatch.paste(movie[i], (0, j * h))
    pal = swatch.quantize(255, method=Image.MAXCOVERAGE, kmeans=2)
    fr = [f.quantize(palette=pal, dither=Image.NONE) for f in movie]
    fr[0].save(out, save_all=True, append_images=fr[1:], duration=1000 // fps, loop=0, optimize=True)


def icon_sheet(out):
    ink = (4, 10, 5)
    states = ((ink, (60, 84, 64), PHOSPHOR), (PHOSPHOR, PHOSPHOR, ink), (ink, AMBER, AMBER), (ink, (30, 42, 32), (58, 84, 63)))
    things = {k: v for k, v in {**UNITS, **BUILDINGS}.items() if 'packed' not in k and k != 'mine'}
    rows = math.ceil(len(things) / 8)
    im = Image.new('RGB', (1920, 216 + rows * 164), BACK)
    d = ImageDraw.Draw(im)

    def button(x, y, w, h, fill, edge):
        d.polygon([(x, y), (x + w - 8, y), (x + w, y + 8), (x + w, y + h), (x + 8, y + h), (x, y + h - 8)], fill=fill, outline=edge)
    for i, key in enumerate(icons.GLYPHS):
        x, m = 20 + i * 126, icons.mask(key)
        for j, (fill, edge, col) in enumerate(states):
            a = np.zeros((16, 16, 4), 'uint8')
            a[m] = (*col, 255)
            g = Image.fromarray(a).resize((48, 48), 0)
            bx, by = x + j % 2 * 58, 20 + j // 2 * 58
            button(bx, by, 54, 54, fill, edge)
            im.paste(g, (bx + 3, by + 3), g)
        d.text((x + 56, 150), key, font=font('mono.ttf', 18), fill=TEXT, anchor='mm')
    for i, (key, (name, hull, top, _)) in enumerate(things.items()):
        x, y = 20 + i % 8 * 236, 196 + i // 8 * 164
        button(x, y, 222, 152, ink, (60, 84, 64))
        a = icons.unit(hull, top, checks.outline(hull, top))
        g = Image.fromarray(a).resize((a.shape[1] * 3, a.shape[0] * 3), 0)
        im.paste(g, (x + 50, y + 14), g)
        d.text((x + 111, y + 132), name.upper(), font=font('mono.ttf', 17), fill=TEXT, anchor='mm')
    im.save(out)


def check(keys):
    failed = set()
    chosen = pick(keys, {**UNITS, **BUILDINGS})
    for limits, group, pool in ((checks.LIMITS, [k for k in chosen if k in UNITS or k in EXAMPLES and k not in STATIC], UNITS),
                                (checks.BUILDING_LIMITS, [k for k in chosen if k in STATIC], BUILDINGS)):
        outlines = {k: checks.outline(v[1], v[2]) for k, v in pool.items() if k not in ('pilot', 'mine')}
        for key in group:
            if key in ('pilot', 'mine'):        # too small for these rules
                continue
            _, hull, top, _ = ALL[key]
            m, who = checks.measure(hull, top, {k: o for k, o in outlines.items() if k != key})
            bad = [c for c in limits if not checks.passes(limits, c, m[c])]
            if bad:
                failed.add(id(limits))
            print(f"{'FAIL' if bad else 'ok  '} {key:14s} " + '  '.join(f"{c} {m[c]:.2f}{'!' if c in bad else ''}" for c in limits) + f'  (closest: {who})')
        if id(limits) in failed:
            print('Limits: ' + '; '.join(f'{c} {lo:.2f}-{hi:.2f} ({text})' for c, (lo, hi, text) in limits.items()))
    return 1 if failed else 0


def grid(frames, cols):
    n = frames[0].shape[0]
    rows = math.ceil(len(frames) / cols)
    out = np.zeros((rows * n, cols * n, 4), 'uint8')
    for i, f in enumerate(frames):
        out[i // cols * n:(i // cols + 1) * n, i % cols * n:(i % cols + 1) * n] = f
    return Image.fromarray(out, 'RGBA')


def export(items, folder, scanner, hurt, teams=('template',)):
    folder.mkdir(parents=True, exist_ok=True)
    for key, (name, hull, top, heads) in items.items():
        meta = dict(name=name, headings=heads, art_pixel=round(1 / ART, 4), layers={})
        for layer, fn in (('hull', hull), ('top', top)):
            if fn is None:
                continue
            sprite, turns = fn(), 32 if layer == 'top' else heads
            pz = Pixelizer(sprite, ART)
            pix = [pz.at(i * 360 / turns) for i in range(turns)]
            cols = min(8, turns)
            for team in ([None] if is_prop(key) else list(teams)):
                stem = '_'.join(v for v in (key, layer, team) if v)
                pairs = [frame(p, team) for p in pix]
                grid([a for a, _ in pairs], cols).save(folder / f'{stem}.png')
                if any(b[..., 3].any() for _, b in pairs):
                    grid([b for _, b in pairs], cols).save(folder / f'{stem}_glow.png')
                for level, word in ((1, 'hurt'), (2, 'critical')) if hurt and team else ():
                    worse = [frame(p, team, damage=level) for p in pix]
                    grid([a for a, _ in worse], cols).save(folder / f'{stem}_{word}.png')
                    if any(b[..., 3].any() for _, b in worse):
                        grid([b for _, b in worse], cols).save(folder / f'{stem}_{word}_glow.png')
            if scanner:
                for side in (['scrap'] if key.startswith('scrap') else ['friend'] if is_prop(key) else ['friend', 'enemy']):
                    grid([scan_frame(p, side) for p in pix], cols).save(folder / f'{key}_{layer}_scan_{side}.png')
            info = dict(frame=pix[0].n, columns=cols, headings=turns)
            if layer == 'hull':
                info.update(fans=[[round(v, 1) for v in f] for f in sprite.fans], headlights=[list(p) for p in sprite.nose],
                            ground_glow=[list(g) for g in sprite.glows])
                if sprite.breathes:
                    info['breath'] = list(BREATH)     # seconds, dimmest, brightest
            else:
                info['muzzle_x'] = round(sprite.silhouette().bounds[2], 1)
            meta['layers'][layer] = info
        (folder / f'{key}.json').write_text(json.dumps(meta, indent=1))
        print(f'{key}: ' + ', '.join(f"{k} {v['headings']} x {v['frame']} px" for k, v in meta['layers'].items()))


def export_effects(folder):
    folder.mkdir(parents=True, exist_ok=True)
    meta = {}
    for key, (name, _, size, count, fps, loops, heads) in bursts.BURSTS.items():
        rows = [bursts.frames(key, i * math.tau / heads) for i in range(heads)]
        cols = count if heads > 1 else min(count, 8)
        flat = [f for r in rows for f in r]
        grid([a for a, _ in flat], cols).save(folder / f'{key}.png')
        if any(b[..., 3].any() for _, b in flat):
            grid([b for _, b in flat], cols).save(folder / f'{key}_glow.png')
        meta[key] = dict(name=name, frame=size, frames=count, columns=cols, fps=fps, loops=loops, headings=heads)
        print(f'{key}: {count} frames' + (f' x {heads} headings' if heads > 1 else ''))
    (folder / 'effects.json').write_text(json.dumps(meta, indent=1))


def export_icons(folder):
    folder.mkdir(parents=True, exist_ok=True)
    for key in icons.GLYPHS:
        a = np.zeros((16, 16, 4), 'uint8')
        a[icons.mask(key)] = 255
        Image.fromarray(a).save(folder / f'order_{key}.png')
    for key, (_, hull, top, _) in {**UNITS, **BUILDINGS, **BROOD}.items():
        Image.fromarray(icons.unit(hull, top, checks.outline(hull, top))).save(folder / f'unit_{key}.png')
    print(f'{len(icons.GLYPHS)} orders, {len(UNITS) + len(BUILDINGS) + len(BROOD)} units and buildings')


def model(items, folder):
    folder.mkdir(parents=True, exist_ok=True)
    for key, (name, hull, top, _) in items.items():
        for team in ([None] if is_prop(key) else ['blue', 'red']):
            for layer, fn in (('hull', hull), ('top', top)):
                if fn:
                    path = folder / '_'.join(v for v in (key, layer, team) if v)
                    mesh.write(fn(), path, team or 'blue', layer == 'top', key in STATIC or is_prop(key))
        print(f'{key}: written')


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('command', choices=['list', 'card', 'sheet', 'battle', 'base', 'demo', 'icon_sheet', 'check', 'export', 'effects', 'icons', 'model', 'camera'])
    ap.add_argument('keys', nargs='*')
    ap.add_argument('-o', '--out', type=Path)
    ap.add_argument('--team', choices=['blue', 'red'], default='blue')
    ap.add_argument('--scanner', action='store_true', help='export: also write the scanner look')
    ap.add_argument('--teams', nargs='+', default=['template'], help='export: team looks (template, blue, red); the game recolours the template')
    ap.add_argument('--damage', action='store_true', help='export: also write hurt and critical versions')
    a = ap.parse_args()
    if a.command == 'list':
        for title, pool in (('Units', UNITS), ('Examples', EXAMPLES), ('Buildings', BUILDINGS), ('Props', PROPS)):
            print(title + ': ' + ', '.join(pool))
        return 0
    if a.command == 'check':
        return check(a.keys)
    if a.command in ('card', 'camera') and len(a.keys) != 1:
        sys.exit(f'{a.command} needs exactly one key')
    items = pick(a.keys, GAME)
    if a.command in ('export', 'effects', 'icons', 'model'):
        folder = a.out or Path({'export': 'sprites', 'model': 'models'}.get(a.command, a.command))
        if a.command == 'export':
            export(items, folder, a.scanner, a.damage, a.teams)
        elif a.command == 'model':
            model(items, folder)
        else:
            (export_effects if a.command == 'effects' else export_icons)(folder)
        return 0
    out = a.out or Path('_'.join([a.command, *a.keys[:1]]) + ('.gif' if a.command == 'demo' else '.png'))
    out.parent.mkdir(parents=True, exist_ok=True)
    if a.command == 'card':
        card(a.keys[0], out)
    elif a.command == 'sheet':
        sheet(items, out)
    elif a.command in ('battle', 'base', 'demo', 'icon_sheet'):
        {'battle': battle, 'base': base, 'demo': demo, 'icon_sheet': icon_sheet}[a.command](out)
    else:
        _, hull, top, _ = ALL[a.keys[0]]
        smooth.render(hull(), top() if top else None, 6, a.team, (40, 37, 35)).save(out)
    print(out)
    return 0


if __name__ == '__main__':
    sys.exit(main())
