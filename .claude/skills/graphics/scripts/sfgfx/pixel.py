"""Pixel art from buffers. Each art pixel gets one material and one light level; colours are never averaged."""
import math
from dataclasses import dataclass
from functools import lru_cache

import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation, gaussian_filter

from . import palette as C
from .bake import Buffers, noise

ART = 640 / 1152        # art pixels per game px: the world is drawn at 640x360, three screen px each at 1080p
SUB = 6                 # samples per art pixel, each way
CROSS = np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]])
# Small bright things win their pixel even when they cover less than half of it.
WEIGHT = {C.ID[m]: 1.7 for m in (*C.LIGHTS, *C.TEAM_LIT)} | {C.ID['steel']: 1.35, C.ID['bolt']: .2}


@lru_cache(maxsize=8)
def grain(h, w):
    """Even but irregular threshold pattern. A regular dither grid looks digital."""
    a = np.random.default_rng(5).random((h, w))
    for _ in range(4):
        a = a - gaussian_filter(a, 1.1, mode='wrap')
        a = a.ravel().argsort().argsort().reshape(h, w) / (h * w)
    return a


@dataclass
class Pixels:
    mat: np.ndarray
    light: np.ndarray
    solid: np.ndarray
    dirt: np.ndarray
    chips: np.ndarray
    rim: tuple = None    # (r, g, b, alpha) for the lit-side outline instead of soft black (Brood: wet flesh)

    @property
    def n(self):
        return self.mat.shape[0]


class Pixelizer:
    """Bakes a sprite once, then draws it at any heading. Lighting stays fixed in the world, so every heading differs."""

    def __init__(self, sprite, scale=ART, seed=5):
        self.buf = Buffers(sprite, scale * SUB, 3, 2 * SUB)
        self.rim = getattr(sprite, 'rim', None)
        n = self.buf.n
        self.dirt = noise(n, n, round(max(8.1 * SUB, 6), 2), seed * 7 + 1, 3)
        self.chips = noise(n, n, round(2.2 * SUB, 2), seed * 7 + 2, 2)

    def at(self, heading_deg=0.0):
        b, q = self.buf, self.buf.n // SUB
        m = q * SUB

        def spin(a, mode):
            im = Image.fromarray(a.astype('float32')).rotate(-heading_deg, mode)
            a = np.array(im)[:m, :m]
            return a.reshape(q, SUB, q, SUB).transpose(0, 2, 1, 3).reshape(q, q, -1)

        mats = np.rint(spin(b.mat, Image.NEAREST)).astype(int)
        light = spin(b.lit(math.radians(heading_deg)) * b.ao ** .8, Image.BILINEAR)
        votes = np.zeros((q, q, len(C.MATERIALS) + 1))
        for i in np.unique(mats):
            votes[..., i] = (mats == i).sum(2) * WEIGHT.get(i, 1)
        votes[..., 0] = 0
        solid = (mats > 0).mean(2) >= .5
        mat = np.where(solid, votes.argmax(2), 0)
        chosen = mats == mat[..., None]
        light = (light * chosen).sum(2) / (chosen.sum(2) + 1e-6)
        return Pixels(mat, light, solid, spin(self.dirt, Image.BILINEAR).mean(2), spin(self.chips, Image.BILINEAR).mean(2), self.rim)


def colour(p, team=None, worn=True, damage=0):
    """Night palette. damage: 0 fine, 1 hurt, 2 critical. Returns rgb (0-1) and the mask of glowing pixels."""
    dirt = np.clip((p.dirt - .56) * 5.5, -1.1, .35) - (0, .45, .9)[damage] if worn else 0
    level = np.clip(np.floor((p.light - .56) * 5.2 + 2.5 + dirt), 0, 4).astype(int)
    rgb, glow = np.zeros(p.mat.shape + (3,)), np.zeros(p.mat.shape, bool)
    yy, xx = np.mgrid[:p.n, :p.n]
    for i in np.unique(p.mat[p.mat > 0]):
        m, s = C.MATERIALS[i - 1], p.mat == i
        if m in C.TEAM_PAINT:
            rgb[s] = np.array(C.KEY_RAMP if team == C.TEMPLATE else C.TEAM[team or 'blue'])[level[s]]
            if m == 'glowhide':
                glow = glow | s
        elif m in ('pit', 'bladed'):
            rgb[s] = C.PIT
        elif m in C.LIGHTS:
            rgb[s], glow = C.LIGHTS[m], glow | s
        elif m in C.TEAM_LIT:
            bright, deep = (C.KEY_LIGHT['bright'], C.KEY_LIGHT['deep']) if team == C.TEMPLATE else C.TEAM_LIGHT[team or 'blue']
            rgb[s] = bright if m == 'tlight' else np.where((p.light[s] > .60)[:, None], bright, deep)
            glow = glow | s
        else:
            rgb[s] = np.array(C.RAMPS.get(m, C.RAMPS['dark']))[level[s]]
            if m == 'hazard':
                rgb[s & (((xx + yy) // 3) % 2 == 0)] = C.STRIPE
    if worn:
        paint = np.isin(p.mat, [C.ID[m] for m in C.PAINTED])
        rgb[paint & (p.chips > .80)] = C.CHIP_PRIMER
        rgb[paint & (p.chips > .865)] = C.CHIP_METAL
        dim = paint & (p.chips < .20)
        if team == C.TEMPLATE:
            keyed = p.mat == C.ID['team']
            rgb[dim & ~keyed] *= .55
            rgb[dim & keyed] = np.array(C.KEY_WORN)[level[dim & keyed]]
        else:
            rgb[dim] *= .55
    if damage:
        # Scorched patches spread, bare metal shows round them, and lights start to fail.
        burn = np.isin(p.mat, [C.ID[m] for m in (*C.PAINTED, 'rust', 'steel', 'tarp', 'concrete', 'deck')])
        edge, depth = (0, .40, .50)[damage], p.dirt + (p.chips - .5) * .35
        rgb[burn & (depth < edge + .05)] = C.CHIP_PRIMER
        rgb[burn & (depth < edge)] = np.array(C.RAMPS['char'])[np.clip(level + 1, 0, 4)][burn & (depth < edge)]
        dead = glow & (p.chips < (0, .40, .58)[damage])
        rgb[dead & (p.mat != C.ID['glowhide'])], glow = C.PIT, glow & ~dead     # hide goes dull, not black
    return rgb / 255, glow


def light_of(p, rgb, glow, team=None):
    """What the glowing pixels add on top of the sprite. Hide adds a shade darker than its own, or its
    highlights would bleach to white and lose the side's colour."""
    lit = rgb * glow[..., None]
    ramp = np.array(C.KEY_RAMP if team == C.TEMPLATE else C.TEAM[team or 'blue']) / 255
    hide = glow & (p.mat == C.ID['glowhide'])
    for i in range(1, len(ramp)):
        lit[hide & (np.abs(rgb - ramp[i]).max(2) < 1e-6)] = ramp[i - 1]
    return lit


def edges(solid):
    """Outline pixels: full black on the shaded side, soft on the lit side."""
    ring = binary_dilation(solid, CROSS) & ~solid
    soft = ring & ~(np.roll(solid, 1, 0) | np.roll(solid, 1, 1))
    return ring & ~soft, soft


def sheen(p, rgb, soft):
    """2 px wet sheen on the lit side: the soft ring (returned as tint and alpha) and the body's own edge pixels next to it."""
    tint, a = np.array(p.rim[:3]) / 255, p.rim[3]
    # Team pixels stay as they are: the game recolours exact marker colours, and a blended one would stay green.
    inner = p.solid & binary_dilation(soft, CROSS) & ~np.isin(p.mat, [C.ID[m] for m in (*C.TEAM_PAINT, *C.TEAM_LIT)])
    rgb = rgb.copy()
    rgb[inner] = rgb[inner] * (1 - a) + tint * a
    return rgb, tint, a


def frame(p, team=None, worn=True, damage=0):
    """Finished sprite frame and its glow layer, both RGBA uint8."""
    rgb, glow = colour(p, team, worn, damage)
    out = np.zeros((p.n, p.n, 4))
    out[p.solid, :3], out[p.solid, 3] = rgb[p.solid], 1
    hard, soft = edges(p.solid)
    out[hard] = (*[v / 255 for v in C.OUTLINE], 1)
    if p.rim is None:
        out[soft] = (0, 0, 0, .55)
    else:
        wet, tint, a = sheen(p, rgb, soft)
        out[soft] = (*tint, a)
        out[p.solid, :3] = wet[p.solid]
    g = np.zeros_like(out)
    lit = glow & p.solid
    g[lit, :3], g[lit, 3] = light_of(p, rgb, glow, team)[lit], 1
    return (out * 255).round().astype('uint8'), (g * 255).round().astype('uint8')


def scan_frame(p, side='friend'):
    """The same drawing as the scanner sees it: friend (green), enemy (amber) or scrap (white)."""
    table = np.zeros(len(C.MATERIALS) + 1)
    for m, v in C.SCAN_LEVEL.items():
        table[C.ID[m]] = v
    lv = table[p.mat] + (p.light - .56) * 3.4 * (p.mat != C.ID['pit'])
    lv = np.clip(np.floor(lv + (grain(p.n, p.n) - .5) * .72 + .5), 0, 4).astype(int)
    out = np.zeros((p.n, p.n, 4), 'uint8')
    out[p.solid, :3], out[p.solid, 3] = np.array(C.SCAN[side])[lv[p.solid]], 255
    out[binary_dilation(p.solid, CROSS) & ~p.solid] = (*C.SCAN[side][0], 255)
    return out
