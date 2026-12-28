"""Smooth painted-metal render for the target camera, briefings and unit cards."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

from . import palette as C
from .bake import LIGHT, Buffers, noise


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def layers(sprite, scale, team, seed=3):
    b = Buffers(sprite, scale, seed)
    n, k = b.n, b.k
    n1, n2, n3 = noise(n, n, round(9 * k, 2), seed), noise(n, n, round(2.2 * k, 2), seed + 1, 3), noise(n, n, round(28 * k, 2), seed + 2)
    col, emit = np.zeros((n, n, 3)), np.zeros((n, n, 3))
    yy, xx = np.mgrid[:n, :n]
    for i in np.unique(b.mat[b.mat > 0]):
        m, s = C.MATERIALS[i - 1], b.mat == i
        if m in C.LIGHTS:
            emit[s] = np.array(C.LIGHTS[m]) / 255
        elif m in C.TEAM_LIT:
            emit[s] = np.array(C.TEAM_LIGHT[team][0 if m == 'tlight' else 1]) / 255
        else:
            c = np.array(C.SMOOTH_TEAM[team] if m in C.TEAM_PAINT else C.SMOOTH[m]) / 255
            col[s] = c * (1 + (n3[s] - .5) * .5 + (n1[s] - .5) * .35)[:, None]
            if m == 'hazard':
                col[s & (((xx + yy) / k / 5.2) % 1 < .5)] = .13
            if m in C.PAINTED:
                tilt = np.clip(np.hypot(b.slope[..., 0], b.slope[..., 1]), 0, 1)
                chip = (ss(.88, 1.0, tilt * .5 + n2 * .75 + (n1 - .5) * .5) * s)[..., None]
                col = col * (1 - chip) + np.array([.58, .55, .48]) * chip
    diff = b.lit(0)[..., None]
    rgb = col * 1.42 * (np.array([.22, .26, .30]) + diff * np.array([1.23, 1.14, .99])) * b.ao[..., None]
    return rgb, emit, (b.mat > 0).astype(float)


def render(hull, top, scale=6.0, team='blue', background=None):
    """Unit seen from above, smooth. Returns an RGBA image (or RGB if a background colour is given)."""
    ls = [layers(s, scale, team) for s in (hull, top) if s is not None]
    n = max(a.shape[0] for _, _, a in ls) + int(20 * scale)
    rgb, emit, alpha = np.zeros((n, n, 3)), np.zeros((n, n, 3)), np.zeros((n, n))
    for i, (c, e, a) in enumerate(ls):
        o = (n - a.shape[0]) // 2
        sl = np.s_[o:o + a.shape[0], o:o + a.shape[0]]
        if i:
            sh = np.zeros((n, n))
            d = int(1.8 * scale)
            sh[o + d:o + d + a.shape[0], o + d:o + d + a.shape[0]] = a
            rgb *= (1 - gaussian_filter(sh, .7 * scale) * .5)[..., None]
        m = a[..., None]
        rgb[sl], emit[sl], alpha[sl] = rgb[sl] * (1 - m) + c * m, emit[sl] * (1 - m) + e * m, np.maximum(alpha[sl], a)
    bloom = sum(gaussian_filter(emit, (s * scale * .7, s * scale * .7, 0)) * w for s, w in ((1, .4), (2.8, .38), (7, .3)))
    out = np.clip(rgb * np.array([.56, .62, .76]) * 1.1 + emit + bloom, 0, 1)
    if background is not None:
        sh = gaussian_filter(np.roll(alpha, (int(6 * scale), int(5 * scale)), (0, 1)), 1.5 * scale)[..., None] * .6
        bg = np.array(background) / 255 * (1 - sh) + bloom
        m = alpha[..., None]
        return Image.fromarray((np.clip(bg * (1 - m) + out * m, 0, 1) * 255).astype('uint8'))
    a = np.clip(np.maximum(alpha, bloom.max(2) * 1.2), 0, 1)
    return Image.fromarray((np.dstack([out, a]) * 255).astype('uint8'), 'RGBA')
