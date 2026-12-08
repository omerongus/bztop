"""Turn a part list into per-sample buffers: material, height, surface tilt, occlusion."""
import math
from functools import lru_cache

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter, zoom

from .geometry import circ
from .palette import ID

LIGHT = np.array([-.52, -.60, .61])         # from the upper left, fixed in the world
LIGHT = LIGHT / np.linalg.norm(LIGHT)


@lru_cache(maxsize=256)
def noise(h, w, cell, seed, octaves=4):
    """Smooth noise, mean .5."""
    r = np.random.default_rng(seed)
    out, amp = np.zeros((h, w)), 1.0
    for o in range(octaves):
        c = max(cell / 2 ** o, 1.0)
        g = zoom(r.random((int(h / c) + 4, int(w / c) + 4)), c, order=3)[:h, :w] if c > 1 else r.random((h, w))
        out += amp * g
        amp *= .55
    return (out - out.mean()) / (out.std() + 1e-6) * .18 + .5


class Buffers:
    """mat, height, slope (2 channels) and ao, all n x n, centred on the sprite origin, k samples per game px."""

    def __init__(self, sprite, k, seed=3, multiple=2):
        x0, y0, x1, y1 = sprite.silhouette().bounds
        reach = math.ceil(max(abs(x0), abs(y0), abs(x1), abs(y1))) + 4
        # Round up so the origin falls exactly on the centre of every frame: hulls and turrets must line up.
        n = math.ceil(2 * reach * k / multiple) * multiple
        self.k, self.n, self.R = k, n, n / (2 * k)
        self.mat = np.zeros((n, n), int)
        self.height = np.zeros((n, n))
        self.slope = np.zeros((n, n, 2))
        self._rough = noise(n, n, round(9 * k, 2), seed), noise(n, n, round(2.2 * k, 2), seed + 1, 3)
        for i in range(len(sprite.parts) + 1):
            for j, line in sprite.lines:
                if j == i:
                    self._seam(line)
            for j, x, y in sprite.rivets:
                if j == i:
                    r = .75 if sprite.radius < 40 else 1.3
                    a, b = (min(int((v + self.R) * k), n - 1) for v in (x, y))
                    self._part(circ(x, y, r), self.height[b, a] + .9, 'bolt', .7)
            if i < len(sprite.parts):
                p = sprite.parts[i]
                self._part(p['shape'], p['z'], p['mat'], p['bevel'], p.get('decal', False))
        h = np.where(self.mat > 0, self.height, 0)
        occ = sum(np.clip(gaussian_filter(h, s * k) - h, 0, 12) * w for s, w in ((.5, .16), (1.6, .08), (5, .03)))
        self.ao = np.exp(-occ * 1.5)

    def _mask(self, shape, pad=2):
        R, k, n = self.R, self.k, self.n
        x0, y0, x1, y1 = shape.bounds
        a0, b0 = max(int((x0 + R) * k) - pad, 0), max(int((y0 + R) * k) - pad, 0)
        a1, b1 = min(int((x1 + R) * k) + pad + 1, n), min(int((y1 + R) * k) + pad + 1, n)
        if a1 - a0 < 2 or b1 - b0 < 2:
            return None, None
        im = Image.new('L', (a1 - a0, b1 - b0), 0)
        ImageDraw.Draw(im).polygon([((x + R) * k - a0, (y + R) * k - b0) for x, y in shape.exterior.coords], fill=255)
        return np.s_[b0:b1, a0:a1], np.array(im) > 0

    def _part(self, shape, z, mat, bevel, decal=False):
        sl, m = self._mask(shape)
        if m is None or not m.any():
            return
        d = distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1] / self.k
        t = np.clip(d / max(bevel, .05), 0, 1)
        flat = bevel < 1.55 and mat not in ('molten', 'ember')
        prof = bevel * .9 * (t if flat else np.sqrt(np.clip(1 - (1 - t) ** 2, 0, 1)))
        r1, r2 = (r[sl] - .5 for r in self._rough)
        if mat.startswith('rock') or mat == 'soil':
            prof = prof + r1 * 5 + r2 * 1.6
        elif mat in ('hull', 'team', 'dark', 'deck', 'rust', 'steel', 'concrete'):
            prof = prof + r1 * .5
        gy, gx = np.gradient(gaussian_filter(prof, .11 * self.k), 1 / self.k)
        self.mat[sl][m] = ID[mat]
        if not decal:
            self.height[sl][m] = (z + prof - bevel * .9)[m]
            self.slope[sl][m] = np.dstack([gx, gy])[m]

    def _seam(self, line):
        sl, m = self._mask(line.buffer(.32, cap_style=2))
        if m is not None:
            m = m & (self.mat[sl] > 0)
            self.mat[sl][m] = ID['dark']
            self.height[sl][m] -= .8

    def lit(self, heading=0.0):
        """Light on each sample, 0-1, with the sun fixed while the sprite turns."""
        a = -heading
        lx = LIGHT[0] * math.cos(a) - LIGHT[1] * math.sin(a)
        ly = LIGHT[0] * math.sin(a) + LIGHT[1] * math.cos(a)
        nx, ny = -self.slope[..., 0], -self.slope[..., 1]
        return np.clip((nx * lx + ny * ly + LIGHT[2]) / np.sqrt(nx * nx + ny * ny + 1), 0, 1)
