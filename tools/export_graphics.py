#!/usr/bin/env python3
"""Writes every generated graphic of the game into assets/gfx/.

  python tools/export_graphics.py

Sprites, effects, icons and first-person models come from the graphics skill
(.claude/skills/graphics, sf.py): change the part lists there, never the PNGs.
The ground, rock-wall, terrain and scorch textures have no design in the skill;
they are made here from its palette and are PROVISIONAL until the owner has
reviewed them.

Needs: numpy, scipy, pillow, shapely 2.1+.
"""
import math
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parent.parent
SKILL = ROOT / '.claude/skills/graphics/scripts'
OUT = ROOT / 'assets/gfx'
sys.dont_write_bytecode = True
sys.path.insert(0, str(SKILL))
from sfgfx import palette as C  # noqa: E402
from sfgfx.pixel import ART, Pixelizer, frame, grain  # noqa: E402
from sfgfx.props import scrap  # noqa: E402

SPRITES = ['scout', 'light', 'heavy', 'rocket', 'assault', 'sentry', 'artillery', 'harvester', 'constructor', 'pilot',
           'foundry', 'foundry_packed', 'factory', 'factory_packed', 'gun_tower', 'scrap_silo', 'tech_center',
           'repair_depot', 'mine', 'shell', 'bullet', 'rocket_shot', 'mortar_bomb',
           'skitter', 'stalker', 'brute', 'gorger', 'hive_core', 'spawning_pit']
MODELS = [k for k in SPRITES if k not in ('shell', 'bullet', 'rocket_shot', 'mortar_bomb', 'mine', 'pilot')]

# Tiles: 320 art px = 576 game px = nine 64 px grid cells, so they repeat without a seam.
TILE = 320


def sf(*args):
    subprocess.run([sys.executable, '-B', str(SKILL / 'sf.py'), *map(str, args)], check=True)


def noise(cell, seed, n=TILE):
    """Periodic noise, mean 0, standard deviation 1."""
    a = gaussian_filter(np.random.default_rng(seed).random((n, n)), cell / 3, mode='wrap')
    return (a - a.mean()) / a.std()


def relief(height, base, contrast):
    """Light levels of a height map, sun at the upper left."""
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
    b = -gx * .52 - gy * .6
    return base + b / (b.std() + 1e-6) * contrast


def paint(level, ramp):
    """Ramp colours with irregular grain; never blended."""
    n = level.shape[0]
    i = np.clip(np.floor(level + (grain(n, n) - .5) * .75 + .5), 0, len(ramp) - 1).astype(int)
    return np.array(ramp, 'uint8')[i]


def save(rgb, name, alpha=None):
    if alpha is not None:
        rgb = np.dstack([rgb, np.where(alpha, 255, 0).astype('uint8')])
    Image.fromarray(rgb).save(OUT / 'tiles' / f'{name}.png')


def ground():
    height = noise(86, 11) * 3.9 + noise(30, 13) * 1.6 + noise(5.3, 12) * .55
    level = np.clip(relief(gaussian_filter(height, 1, mode='wrap'), 2.05, .55), 0, 4.4)
    rnd = np.random.default_rng(8)
    for vertical in (True, False):
        for k in range(9):                          # painted survey lines: wobbly and broken
            wob = gaussian_filter(rnd.normal(size=TILE), 9, mode='wrap')
            gap = gaussian_filter(rnd.normal(size=TILE), 9, mode='wrap')
            pos = (k * 64 * ART + wob / wob.std() * 1.6).astype(int) % TILE
            dim = .75 * (gap / gap.std() > -.25)
            if vertical:
                level[np.arange(TILE), pos] -= dim
            else:
                level[pos, np.arange(TILE)] -= dim
    save(paint(level, C.GROUND['plain']), 'ground')


def tiles():
    ramps = C.RAMPS
    # Rock walls: lumps of rock lit from the upper left.
    lumps = noise(26, 41) * 3 + noise(9, 42) * 1.2 + noise(3, 43) * .3
    save(paint(np.clip(relief(lumps, 1.9, 1.0), 0, 4), ramps['rock1']), 'rock')
    # Map boundary: dark rock with a worn hazard stripe.
    y, x = np.mgrid[:TILE, :TILE]
    rgb = paint(np.clip(relief(lumps, .8, .6), 0, 4), ramps['rock0'])
    stripe = ((x + y) % 32 < 5) & (noise(7, 44) > -.2)
    rgb[stripe] = ramps['hazard'][1]
    save(rgb, 'boundary')
    # Terrain types. Same ground relief, each with one mark of its own.
    save(paint(np.clip(relief(noise(70, 51) * 4 + noise(20, 52), 1.4, .8), 0, 4), C.GROUND['warm']), 'terrain_high_ground')
    waves = np.sin((y + noise(30, 53) * 5) * math.tau / 20) + noise(12, 54) * .35
    save(paint(np.where(waves > 1.05, 3.0, np.where(waves > .8, 2.0, 1.0)) + noise(60, 55) * .25, C.GROUND['blue']), 'terrain_lake')
    peaks = np.abs(noise(34, 56)) * -6 + noise(8, 57) * .8
    save(paint(np.clip(relief(peaks, 1.7, 1.1), 0, 4), ramps['rock2']), 'terrain_mountains')
    rubble = paint(np.clip(relief(noise(40, 58) * 2 + noise(4, 59) * .5, 1.7, .6), 0, 4), ramps['soil'])
    stones = noise(4.2, 60) > 1.5
    rubble[stones] = ramps['concrete'][3]
    rubble[np.roll(stones, (2, 1), (0, 1)) & ~stones] = ramps['soil'][0]
    save(rubble, 'terrain_rubble')
    swamp = paint(np.clip(relief(noise(46, 61) * 3, 1.5, .6), 0, 4), ramps['tarp'])
    pools = noise(24, 62) > .55
    swamp[pools] = paint(noise(10, 63) * .4 + 1.0, ramps['dark'])[pools]
    swamp[(noise(2.6, 64) > 2.0) & ~pools] = ramps['tarp'][4]
    save(swamp, 'terrain_swamp')


def scorch():
    n = 48
    y, x = np.mgrid[:n, :n] - (n - 1) / 2
    d = np.hypot(x, y) / (n / 2) + noise(6, 71, n) * .13
    solid = d < .82
    solid &= (d < .55) | (grain(n, n) > (d - .55) * 3.4)      # breaks up at the edge, no soft pixels
    save(paint(noise(5, 72, n) * .8 + 1.4, C.RAMPS['scorch']), 'scorch', solid)


def scrap_pieces():
    """Three small piles, so a scrap field doesn't repeat one drawing."""
    for i, (seed, r) in enumerate(((6, 12), (3, 11), (9, 13))):
        p = Pixelizer(scrap(seed, r, 22), ART).at(0)
        body, glow = frame(p)
        Image.fromarray(body).save(OUT / 'sprites' / f'scrap_{i}.png')
        Image.fromarray(glow).save(OUT / 'sprites' / f'scrap_{i}_glow.png')


def main():
    for sub in ('sprites', 'effects', 'icons', 'models', 'tiles'):
        (OUT / sub).mkdir(parents=True, exist_ok=True)
    sf('export', *SPRITES, '--damage', '-o', OUT / 'sprites')
    sf('effects', '-o', OUT / 'effects')
    sf('icons', '-o', OUT / 'icons')
    sf('model', *MODELS, '-o', OUT / 'models')
    scrap_pieces()
    ground()
    tiles()
    scorch()


if __name__ == '__main__':
    main()
