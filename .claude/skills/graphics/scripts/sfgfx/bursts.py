"""Animated effects: fire, smoke, shots, dust. Drawn per pixel from fixed ramps, with no see-through pixels.

An effect is a function (t, size, angle) -> rgb, solid, glow. t runs 0-1 over its life, size is in art pixels,
angle in radians only matters for muzzle flashes.
"""
import math

import numpy as np

from .bake import noise
from .palette import ramp
from .pixel import grain

FIRE = np.array(ramp('fff6d8 ffd465 ff9434 d9521f 7c2a1c'))         # hot to cool
SMOKE = np.array(ramp('17161d 25242d 373640 4d4b54'))               # shaded to lit
DUST = np.array(ramp('23222a 302d31 454039'))
BLAST = np.array(ramp('f4fbff bfe6ff'))


def _space(n):
    yy, xx = np.mgrid[:n, :n] - (n - 1) / 2
    return xx, yy, np.hypot(xx, yy)


def _fields(n, seed, cell=None):
    c = round(cell or max(n / 6, 2.5), 2)
    return noise(n, n, c, seed, 3), noise(n, n, round(max(c / 2, 1.6), 2), seed + 1, 2)


def _loop(n, seed, t, cell):
    """Noise that comes back to where it started, for looping effects."""
    a, b = noise(n, n, cell, seed, 2), noise(n, n, cell, seed + 1, 2)
    return .5 + (a - .5) * math.cos(math.tau * t) + (b - .5) * math.sin(math.tau * t)


def _paint(n, heat, smoky, solid):
    """heat: 1 white to 0 dark red. Below 0 it is smoke, shaded by `smoky` (0-1)."""
    j = grain(n, n) - .5
    rgb = SMOKE[np.clip((smoky * 4 + j * .9).astype(int), 0, 3)].astype(float)
    hot = heat + j * .16 > 0
    rgb[hot] = FIRE[np.clip(((1 - heat) * 5 + j * .9).astype(int), 0, 4)][hot]
    return rgb / 255, solid, solid & hot & (heat > .25)


def _sparks(out, n, count, reach, t, seed, long=1):
    """Flying bits: straight lines out from the middle, each with its own life."""
    rgb, solid, glow = out
    r = np.random.default_rng(seed)
    c = (n - 1) / 2
    for _ in range(count):
        a, v, life = r.uniform(0, math.tau), r.uniform(.45, 1), r.uniform(.45, 1)
        if t > life:
            continue
        d = reach * v * (1 - (1 - t / life) ** 2)
        for k in range(long):
            x, y = int(round(c + (d - k) * math.cos(a))), int(round(c + (d - k) * math.sin(a)))
            if 0 <= x < n and 0 <= y < n:
                rgb[y, x] = FIRE[min(int(t / life * 4) + (k > 0), 4)] / 255
                solid[y, x], glow[y, x] = True, t / life < .8
    return rgb, solid, glow


def explosion(t, n, angle=0, seed=1):
    """Flash, then tumbling fireballs that cool into smoke while bits fly out."""
    xx, yy, d = _space(n)
    R, r = n * .47, np.random.default_rng(seed)
    n1, n2 = _fields(n, seed, max(n / 9, 2.2))
    best, heat, smoky = np.full((n, n), -9.), np.full((n, n), -9.), np.zeros((n, n))
    for k in range(13 if n > 40 else 8):
        a, far, size, late = r.uniform(0, math.tau), r.uniform(.0, .62) ** .8, r.uniform(.22, .40), r.uniform(0, .20)
        age = np.clip((t - late * .5) / (1 - late * .5), 0, 1)
        if t < late * .5:
            continue
        e = 1 - (1 - age) ** 3
        x, y = xx - R * far * e * math.cos(a) - age * R * .10, yy - R * far * e * math.sin(a) + age * R * .10
        q = R * size * (.62 + .58 * e)
        v = 1 - np.hypot(x, y) / q + (n1 - .5) * .9
        win = v > best
        best = np.where(win, v, best)
        heat = np.where(win, 1.06 - 1.85 * age - late * 1.2 + np.clip(v, 0, 1) * .45 + (n2 - .5) * .5, heat)
        smoky = np.where(win, .52 - (x + y) / q * .30 + (n2 - .5) * .5, smoky)
    solid = (best > .10 + max(t - .45, 0) * 1.75) & (d < R)
    rgb, solid, glow = _paint(n, heat, smoky, solid)
    if t < .10:                                         # ragged flash: every arm a different length
        arms = np.zeros((n, n), bool)
        for k in range(9):
            a, reach = k * math.tau / 9 + r.uniform(-.25, .25), R * r.uniform(.45, 1) * (1 if t < .05 else .7)
            u, v = xx * math.cos(a) + yy * math.sin(a), np.abs(-xx * math.sin(a) + yy * math.cos(a))
            arms |= (u > 0) & (u < reach) & (v < R * .16 * (1 - np.clip(u / reach, 0, 1)) + .3)
        arms |= d < R * .30 * (1 + (n1 - .5) * 1.4)
        rgb[arms], solid, glow = FIRE[0 if t < .05 else 1] / 255, solid | arms, glow | arms
        rgb[arms & (d < R * .26)] = FIRE[0] / 255
    elif t < .36:                                       # dust thrown along the ground
        ring = (np.abs(d / R - (.42 + t * 1.55) - (n1 - .5) * .22) < .045) & (n2 > .48) & ~solid
        rgb[ring], solid = DUST[1] / 255, solid | ring
    return _sparks((rgb, solid, glow), n, max(6, n // 4), R * 1.02, t, seed + 5, 2 if n > 40 else 1)


def hit(t, n, angle=0):
    """A shell on armour: white star, then sparks."""
    xx, yy, d = _space(n)
    out = np.zeros((n, n, 3)), np.zeros((n, n), bool), np.zeros((n, n), bool)
    if t < .34:
        q = n * (.40 if t < .15 else .22)
        star = (np.abs(xx) + np.abs(yy) < q * .62) | (np.minimum(np.abs(xx), np.abs(yy)) < .8) & (d < q)
        out[0][star] = FIRE[0 if t < .15 else 1] / 255
        out[1][star] = out[2][star] = True
    return _sparks(out, n, 11, n * .48, t, 3, 2)


def sparks(t, n, angle=0):
    """Welding, repairing, building. Loops."""
    out = np.zeros((n, n, 3)), np.zeros((n, n), bool), np.zeros((n, n), bool)
    for i in range(3):
        out = _sparks(out, n, 4, n * .46, (t + i / 3) % 1, 20 + i)
    c = n // 2
    if int(t * 8) % 3:
        out[0][c - 1:c + 1, c - 1:c + 1] = BLAST[int(t * 8) % 2] / 255
        out[1][c - 1:c + 1, c - 1:c + 1] = out[2][c - 1:c + 1, c - 1:c + 1] = True
    return out


def smoke(t, n, angle=0):
    """One puff. Rocket trails and damaged engines are made of these."""
    xx, yy, d = _space(n)
    n1, n2 = _fields(n, 7, max(n / 3.5, 2.5))
    R = n * .46
    thick = (1 - d / (R * (.40 + .72 * t ** .6))) * 1.3 + (n1 - .5) * 1.5
    return _paint(n, (.35 - t * 2.4) + (n2 - .5) * .4, .62 - (xx + yy) / R * .34 + (n2 - .5) * 1.0, (thick > .05 + t * .62) & (d < R))


def fire(t, n, angle=0):
    """Burning wreck or badly damaged unit. Loops."""
    _, _, d = _space(n)
    f = _loop(n, 30, t, round(max(n / 4, 2.5), 2))
    thick = (1 - d / (n * .44)) + (f - .5) * 2.1
    return _paint(n, thick * 1.05 - .05 + (f - .5) * .5, np.full((n, n), .4), (thick > .16) & (d < n * .47))


def dust(t, n, angle=0):
    """Kicked up by lift fans. A ring, drawn under the unit. Loops."""
    _, _, d = _space(n)
    f = _loop(n, 40, t, round(max(n / 11, 2.2), 2))
    r = d / (n * .48)
    band = 1 - np.abs(r - .76) / .22
    solid = (band * .62 + (f - .5) * 2.5 > .62) & (r < 1)
    tone = np.clip((band * 1.6 + (f - .5) * 3 + grain(n, n) * .8).astype(int), 0, 2)
    return DUST[tone] / 255, solid, np.zeros((n, n), bool)


def _muzzle(t, n, angle, length, width, brake):
    xx, yy, _ = _space(n)
    u, v = xx * math.cos(angle) + yy * math.sin(angle), np.abs(-xx * math.sin(angle) + yy * math.cos(angle))
    f = noise(n, n, 2.4, 50, 2)
    if t < .67:
        k = 1 if t < .33 else .68
        L = length * k
        along = np.clip(u / L, 0, 1)
        jet = (u > -1) & (u < L) & (v < width * k * (1 - along) ** .7 * (1 + (f - .5) * .6) + .5)
        side = (u > -brake * .45) & (v < brake * k) & (np.abs(u + v * .35) < 1.1) if brake else np.zeros((n, n), bool)
        heat = 1.1 - t * .9 - np.clip(u, 0, None) / L * .55 - v / max(width, 1) * .35
        return _paint(n, heat, np.full((n, n), .6), jet | side)
    puff = np.hypot(u - length * .55, v) < width * 1.15 * (1 + (f - .5) * 1.6)
    return _paint(n, np.full((n, n), -1.), .7 + (f - .5) * 2, puff & (f > .42))


def muzzle_cannon(t, n, angle=0):
    """Muzzle at the frame centre. The side jets come from the muzzle brake."""
    return _muzzle(t, n, angle, n * .46, n * .13, n * .22)


def muzzle_gun(t, n, angle=0):
    return _muzzle(t, n, angle, n * .42, n * .14, 0)


def pickup(t, n, angle=0):
    """Scrap collected: a small amber cross that opens and fades."""
    xx, yy, d = _space(n)
    q = n * .46 * math.sin(min(t * 1.4, 1) * math.pi / 2)
    on = (np.minimum(np.abs(xx), np.abs(yy)) < .8) & (d < q) & (d > q * max(t * 1.5 - .5, 0))
    rgb = np.zeros((n, n, 3))
    rgb[on] = FIRE[1 if t < .6 else 2] / 255
    return rgb, on, on.copy()


# key: (name, function, size in art px, frames, frames per second, loops, headings)
BURSTS = {
    'explosion_large': ('Explosion, large', explosion, 72, 18, 20, False, 1),
    'explosion_small': ('Explosion, small', lambda t, n, a=0: explosion(t, n, a, 9), 32, 12, 20, False, 1),
    'hit': ('Hit', hit, 18, 6, 18, False, 1),
    'smoke': ('Smoke puff', smoke, 18, 9, 10, False, 1),
    'fire': ('Fire', fire, 18, 8, 10, True, 1),
    'sparks': ('Work sparks', sparks, 20, 12, 12, True, 1),
    'dust': ('Hover dust', dust, 56, 8, 8, True, 1),
    'muzzle_cannon': ('Cannon flash', muzzle_cannon, 34, 3, 18, False, 32),
    'muzzle_gun': ('Machine-gun flash', muzzle_gun, 16, 2, 24, False, 32),
    'pickup': ('Scrap collected', pickup, 14, 6, 15, False, 1),
}


def frames(key, angle=0.0):
    """Finished frames as RGBA uint8, plus the glow layer for each."""
    _, fn, n, count, _, loops, _ = BURSTS[key]
    out = []
    for i in range(count):
        rgb, solid, glow = fn(i / count if loops else (i + .02) / count, n, angle)
        a, g = np.zeros((n, n, 4), 'uint8'), np.zeros((n, n, 4), 'uint8')
        px = (np.clip(rgb, 0, 1) * 255).astype('uint8')
        a[solid, :3], a[solid, 3] = px[solid], 255
        g[glow, :3], g[glow, 3] = px[glow], 255
        out.append((a, g))
    return out
