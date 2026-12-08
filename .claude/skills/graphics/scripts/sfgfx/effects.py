"""Analogue screen effects for previews. The Godot shaders in assets/godot do the same job in the game.

tired_tube: top-down view. field_glass: cockpit. bad_feed: only when something is wrong.
None of them bends the picture, so mouse clicks still land where they should.
"""
import math

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as gf, gaussian_filter1d as g1, map_coordinates

from .bake import noise

LUM = np.array([.30, .59, .11])


def _each(a, f):
    return np.dstack([f(a[..., c], c) for c in range(3)])


def _fringe(a, amount):
    """Red grows, blue shrinks: nothing at the centre, most in the corners."""
    h, w = a.shape[:2]
    yy, xx = np.mgrid[:h, :w].astype(float)
    dx, dy = (xx - w / 2) / (w / 2), (yy - h / 2) / (w / 2)
    r2, out = dx * dx + dy * dy, a.copy()
    for c, k in ((0, amount), (2, -amount)):
        out[..., c] = map_coordinates(a[..., c], [yy - dy * r2 * k, xx - dx * r2 * k], order=1, mode='nearest')
    return out


def _film(h, w, seed):
    n = gf(np.random.default_rng(seed).normal(size=(h // 2 + 1, w // 2 + 1)), .55)
    return (n / n.std()).repeat(2, 0).repeat(2, 1)[:h, :w]


def _vignette(h, w, amount):
    yy, xx = np.mgrid[:h, :w]
    return (1 - amount * np.clip(((xx / w - .5) ** 2 * 1.15 + (yy / h - .5) ** 2) * 2.6 - .18, 0, 1))[..., None]


def _ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def tired_tube(a, strength=1.0, px=3, fringe=1.0):
    """Old colour screen. px = screen pixels per art pixel."""
    s, (h, w) = strength, a.shape[:2]
    o = _each(a, lambda c, i: g1(gf(c, .35), (1.15, .75, 1.35)[i], axis=1))
    o = _fringe(o, 4.2 * s * fringe)
    shift = 1.15 * s * (.35 + .65 * fringe)
    grid = np.mgrid[:h, :w].astype(float)
    o[..., 0] = map_coordinates(o[..., 0], grid + np.array([0, shift])[:, None, None], order=1, mode='nearest')
    o[..., 2] = map_coordinates(o[..., 2], grid - np.array([.5 * s, shift])[:, None, None], order=1, mode='nearest')
    lum = np.clip(o @ LUM, 0, 1)
    row = np.abs(np.arange(h) % px - (px - 1) / 2) / (px / 2)
    o *= (1 - row[:, None] ** 1.6 * (.62 - .48 * np.sqrt(lum)) * s)[..., None] * 1.17
    mask = np.ones((h, w, 3))
    for c in range(3):
        mask[:, np.arange(w) % 3 != c, c] = 1 - .13 * s
    o *= mask * 1.05
    o = o + sum(_each(o, lambda c, _: gf(c, q)) * k for q, k in ((3, .15), (11, .13), (34, .08))) * s
    tint = noise(h, w, 520.0, 61, 2) - .5
    o *= np.dstack([1 + tint * .34 * s, np.ones((h, w)), 1 - tint * .34 * s])
    o *= 1 + (_film(h, w, 4) * .035 * s)[..., None]
    return np.clip(o * _vignette(h, w, .50 * s) + np.array([.006, .010, .009]), 0, 1)


def field_glass(a, strength=1.0):
    """Scratched periscope."""
    s, (h, w) = strength, a.shape[:2]
    yy, xx = np.mgrid[:h, :w]
    r = np.clip(((xx / w - .5) ** 2 + (yy / h - .5) ** 2) * 3.2 - .22, 0, 1)[..., None]
    o = _each(a, lambda c, _: gf(c, .75)) * (1 - r) + _each(a, lambda c, _: gf(c, 1.5)) * r
    o = _fringe(o, 5.2 * s)
    hot = np.clip(o @ LUM - .46, 0, 1) / .54
    o = o + (gf(hot, 5) * .6 + gf(hot, 15) * .5)[..., None] * np.array([1, .46, .24]) * .62 * s
    lum = o @ LUM
    o = o * (1 + (_film(h, w, 2) * .085 * s)[..., None] * (1.25 - lum[..., None] * .6)) + (_film(h, w, 3) * .010 * s)[..., None]
    rr, im = np.random.default_rng(12), Image.new('L', (w, h))
    d = ImageDraw.Draw(im)
    for _ in range(46):
        x, y, q = rr.uniform(0, w), rr.uniform(0, h), rr.uniform(.8, 2.6)
        d.ellipse([x - q, y - q, x + q, y + q], fill=int(rr.uniform(60, 190)))
    for _ in range(13):
        x, y, t, n = rr.uniform(0, w), rr.uniform(0, h), rr.uniform(-.5, .35), rr.uniform(60, 330)
        d.line([x, y, x + n * math.cos(t), y + n * math.sin(t)], fill=int(rr.uniform(50, 120)), width=1)
    dirt = gf(np.array(im) / 255., .6)[..., None]
    smear, amb = _ss(.55, .85, noise(h, w, 230.0, 91, 4))[..., None], gf(lum, 40)[..., None]
    o = o * (1 - dirt * .35) + dirt * (amb * 1.5 + .045) * np.array([1, .93, .8]) * s + smear * (amb * .30 + .006) * np.array([1, .9, .74]) * s
    return np.clip(o * _vignette(h, w, .42 * s) * np.array([1.03, 1.0, .95]), 0, 1)


def bad_feed(a, strength=1.0, px=3):
    """Failing video link. For damage, jamming and losses, never all the time."""
    s, (h, w) = strength, a.shape[:2]
    r, rows = np.random.default_rng(21), h // px + 1
    jit = g1(r.normal(size=rows), 1.2) * .95 + (r.random(rows) > .985) * r.uniform(3, 9, rows)
    tear = int(h * .8) // px
    jit[tear:tear + 3] += np.array([10, 17, 7])[:len(jit[tear:tear + 3])]
    jit = (jit * s).repeat(px)[:h]
    yy, xx = np.mgrid[:h, :w].astype(float)
    a = _each(a, lambda c, _: map_coordinates(c, [yy, xx - jit[:, None]], order=1, mode='nearest'))
    y = a @ LUM
    u, v = a[..., 2] - y, a[..., 0] - y
    y = g1(gf(y, .4), .8, axis=1)
    y = y + (y - g1(y, 2.6, axis=1)) * .75 * s
    y += np.roll(y, 15, 1) * .075 * s + _film(h, w, 5) * .014 * s * (.6 + y * 1.5)
    u, v = (np.roll(g1(gf(c, .9), 5.2, axis=1), int(4.5 * s), 1) * 1.22 for c in (u, v))
    o = np.dstack([y + v, y - (.30 * v + .11 * u) / .59, y + u])
    o *= (1 - .10 * s * ((np.arange(h) // px) % 2))[:, None, None]
    for _ in range(9):
        q, x0, n = int(r.uniform(0, h - px)), int(r.uniform(0, w * .9)), int(r.uniform(30, 210))
        part = o[q:q + max(1, px - 1), x0:x0 + n]
        part += np.linspace(.42, .05, part.shape[1])[None, :, None] * s
    return np.clip(o * np.array([.97, 1.02, .97]) * _vignette(h, w, .34 * s) + np.array([.012, .016, .018]), 0, 1)
