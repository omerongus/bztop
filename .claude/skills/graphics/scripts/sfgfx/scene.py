"""Preview scenes: ground, ground light, shadows, sprites. For judging art, not for use in the game."""
import math

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

from . import palette as C
from .bake import noise
from .pixel import ART, Pixelizer, colour, edges, grain, sheen

CHANNEL = {'blue': 0, 'red': 1, 'warm': 2}
_cache = {}


def pixels(fn, scale, seed):
    key = (fn, round(scale, 4), seed)
    if key not in _cache:
        sprite = fn()
        _cache[key] = (sprite, Pixelizer(sprite, scale, seed))
    return _cache[key]


def place(shape, n, x, y):
    """Slices for an n x n stamp centred on x, y, clipped to the canvas."""
    h, w = shape[:2]
    px, py = int(round(x - n / 2)), int(round(y - n / 2))
    X0, Y0, X1, Y1 = max(px, 0), max(py, 0), min(px + n, w), min(py + n, h)
    if X1 <= X0 or Y1 <= Y0:
        return None
    return np.s_[Y0:Y1, X0:X1], np.s_[Y0 - py:Y1 - py, X0 - px:X1 - px]


class Scene:
    """Works in art pixels. `scale` is art pixels per game px."""

    def __init__(self, w, h, scale=ART, seed=11, grid=True):
        self.w, self.h, self.scale = w, h, scale
        self.lit = np.zeros((h, w, 3))
        self.shade = np.zeros((h, w), bool)
        self.items = []
        self.flat = None
        self.floor = None           # h x w x 3 (0-1): a game terrain tile to stand on, instead of the plain ground
        base = (noise(h, w, 86.0, seed, 6) - .5) * 22 + (noise(h, w, 30.0, seed + 2, 5) - .5) * 9 + (noise(h, w, 5.3, seed + 1, 4) - .5) * 3
        gy, gx = np.gradient(gaussian_filter(base, 1))
        b = -gx * .52 - gy * .6
        self.level = np.clip(2.05 + b / (b.std() + 1e-6) * .55, 0, 4.4)
        if grid:
            r = np.random.default_rng(8)
            for k in range(0, int(w / scale) + 1, 64):
                self._gridline(r, k * scale, h, True)
            for k in range(0, int(h / scale) + 1, 64):
                self._gridline(r, k * scale, w, False)
        self.flash = []
        self.bursts = []

    def _gridline(self, r, at, n, vertical):
        """Painted survey line: wobbly and broken, never ruler-straight."""
        wob = gaussian_filter(r.normal(size=n), 9, mode='wrap')
        gap = gaussian_filter(r.normal(size=n), 9, mode='wrap')
        pos = np.clip((at + wob / wob.std() * 1.6).astype(int), 0, (self.w if vertical else self.h) - 1)
        dim = .75 * (gap / gap.std() > -.25)
        if vertical:
            self.level[np.arange(n), pos] -= dim
        else:
            self.level[pos, np.arange(n)] -= dim

    def pool(self, x, y, r, channel, amount):
        yy, xx = np.ogrid[:self.h, :self.w]
        self.lit[..., CHANNEL[channel]] += np.clip(1 - np.hypot(xx - x, yy - y) / r, 0, 1) ** 2 * amount

    def cone(self, x, y, angle, length, half=.30, amount=.95):
        yy, xx = np.mgrid[:self.h, :self.w]
        d = np.hypot(xx - x, yy - y)
        off = np.abs((np.arctan2(yy - y, xx - x) - angle + np.pi) % math.tau - np.pi)
        t = np.clip((off - half * .35) / (half * .65), 0, 1)
        self.lit[..., 2] += np.clip(1 - d / length, 0, 1) ** 1.3 * (1 - t * t * (3 - 2 * t)) * amount

    def add(self, fn, x, y, heading=0, team=None, height=8, seed=5, glow=.74, lamps=True, damage=0):
        """Draw fn()'s sprite at art px x, y. height = how far the shadow falls (0: none)."""
        sprite, pz = pixels(fn, self.scale, seed)
        p, k = pz.at(heading), self.scale
        self.items.append((p, x, y, team, damage))
        a = math.radians(heading)
        c, s = math.cos(a), math.sin(a)

        def world(ex, ey):
            return x + (ex * c - ey * s) * k, y + (ex * s + ey * c) * k
        if height:
            q = place(self.shade.shape, p.n, x + height * .8 * k, y + height * k)
            if q:
                self.shade[q[0]] |= p.solid[q[1]]
        for ex, ey, r, ch, amount in sprite.glows:
            if ch != 'team' or team:
                self.pool(*world(ex, ey), r * k, team if ch == 'team' else ch, amount)
        if team and glow:
            for ex, ey, r in sprite.fans:
                self.pool(*world(ex - 3, ey * 1.5), (24 + r * 3.7) * k, team, glow)
            if lamps:
                for ex, ey in sprite.nose:
                    self.cone(*world(ex, ey), a, 140 * k)

    def unit(self, hull, top, x, y, heading, team, aim=None, seed=5, **kw):
        self.add(hull, x, y, heading, team, seed=seed, **kw)
        if top:
            self.add(top, x, y, heading if aim is None else aim, team, height=0, seed=seed + 20, glow=0, damage=kw.get('damage', 0))

    def muzzle(self, x, y):
        self.flash.append((int(x), int(y)))
        self.pool(x, y, 95 * self.scale, 'warm', 1.5)

    def burst(self, pair, x, y, under=False):
        """One frame from bursts.frames(). under=True draws it below the units."""
        self.bursts.append((pair, x, y, under))

    def _burst(self, out, glow, under):
        for (a, g), x, y, low in self.bursts:
            q = place(out.shape, a.shape[0], x, y) if low == under else None
            if q:
                m, k = a[q[1]][..., 3] > 0, g[q[1]]
                out[q[0]][m] = a[q[1]][m][:, :3] / 255
                glow[q[0]][m] = k[m][:, :3] / 255 * (k[m][:, 3:] > 0)

    def render(self, px=3, bloom=.28):
        by = grain(self.h, self.w)
        lv = np.where(self.shade, self.level * .25 - .3, self.level)
        lit = np.where(self.shade[..., None], self.lit * .45, self.lit)
        out = np.array(C.GROUND['plain'])[np.clip(np.floor(lv + (by - .5) * .75 + .5), 0, 5).astype(int)].astype(float)
        ch, t = lit.argmax(2), lit.max(2)
        on = t > .16 + by * .22
        i = np.clip(np.floor(lv * .8 + t * 2.3 + (by - .5) * .8 + .1), 0, 5).astype(int)
        out[on] = np.array([C.GROUND['blue'], C.GROUND['red'], C.GROUND['warm']])[ch[on], i[on]]
        out /= 255
        if self.floor is not None:
            lamp = np.array([C.GROUND[k][-1] for k in ('blue', 'red', 'warm')]) / 255
            out = self.floor * np.where(self.shade, .45, 1)[..., None] + np.clip(lit, 0, 1) @ lamp * .3
        glow = np.zeros_like(out)
        self._burst(out, glow, True)
        for p, x, y, team, damage in self.items:
            q = place(out.shape, p.n, x, y)
            if not q:
                continue
            rgb, g = colour(p, team, damage=damage)
            hard, soft = edges(p.solid)
            out[q[0]][hard[q[1]]] = np.array(C.OUTLINE) / 255
            if p.rim is None:
                out[q[0]][soft[q[1]]] *= .45
            else:
                rgb, tint, a = sheen(p, rgb, soft)
                out[q[0]][soft[q[1]]] = out[q[0]][soft[q[1]]] * (1 - a) + tint * a
            glow[q[0]][(hard | soft)[q[1]]] = 0
            s = p.solid[q[1]]
            out[q[0]][s] = rgb[q[1]][s]
            glow[q[0]][s] = (rgb * g[..., None])[q[1]][s]
        self._burst(out, glow, False)
        yy, xx = np.mgrid[:self.h, :self.w]
        for X, Y in self.flash:
            d = np.abs(xx - X) + np.abs(yy - Y)
            star = (d <= 5) | ((yy == Y) & (np.abs(xx - X) <= 10)) | ((xx == X) & (np.abs(yy - Y) <= 8))
            out[star] = np.array(C.ramp('ffb84a')[0]) / 255
            out[d <= 3] = np.array(C.LIGHTS['white']) / 255
            glow[star] = out[star]
        big, g = (a.repeat(px, 0).repeat(px, 1) for a in (out, glow))
        k = px / 1.8
        halo = sum(gaussian_filter(g, (s * k, s * k, 0)) * w for s, w in ((1, .75), (2.8, .7), (7, .55), (16, .3)))
        return np.clip(big + halo * bloom, 0, 1)


def image(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype('uint8'))
