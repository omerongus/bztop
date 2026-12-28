"""Measurable checks. Limits were set from the approved roster: a near miss is a question, not a verdict."""
from shapely import affinity
from shapely.ops import unary_union

import numpy as np

from . import palette as C
from .pixel import Pixelizer

LIMITS = {
    'mirror': (.80, .95, 'left and right halves of the hull outline match'),
    'back': (0, .80, 'outline overlaps itself when turned around'),
    'twin': (0, .80, 'outline overlap with the closest other unit, any heading'),
    'team': (.20, .36, 'team colour, paint and lights'),
    'rust': (.04, .12, 'rust'),
    'hazard': (0, .20, 'yellow stripes'),
}

BUILDING_LIMITS = {
    'twin': (0, .85, 'outline overlap with the closest other building, any heading'),
    'team': (.10, .32, 'team colour, paint and lights'),
    'rust': (.03, .12, 'rust'),
    'hazard': (0, .10, 'yellow stripes'),
}


def outline(hull, top=None):
    shapes = [hull().silhouette()] + ([top().silhouette()] if top else [])
    return unary_union(shapes).buffer(.4).buffer(-.4)


def overlap(a, b):
    return a.intersection(b).area / a.union(b).area


def measure(hull, top, others):
    """others: {key: outline}. Returns {check: value} and the closest other unit."""
    h, full = hull().silhouette().buffer(.3), outline(hull, top)
    twin, who = 0, '-'
    for key, o in others.items():
        for deg in range(0, 360, 15):
            v = overlap(full, affinity.rotate(o, deg, origin=(0, 0)))
            if v > twin:
                twin, who = v, key
    mats = Pixelizer(hull(), 1.0).at(0).mat
    if top:
        t = Pixelizer(top(), 1.0).at(0).mat
        n = max(len(mats), len(t))
        mats, t = (np.pad(a, ((n - len(a)) // 2, (n - len(a) + 1) // 2)) for a in (mats, t))
        mats = np.where(t > 0, t, mats)
    total = (mats > 0).sum()

    def share(*names):
        return float(sum((mats == C.ID[m]).sum() for m in names) / total)
    return dict(mirror=overlap(h, affinity.scale(h, 1, -1, origin=(0, 0))), back=overlap(full, affinity.rotate(full, 180, origin=(0, 0))),
                twin=twin, team=share(*C.TEAM_PAINT, *C.TEAM_LIT), rust=share('rust'), hazard=share('hazard')), who


def passes(limits, check, value):
    lo, hi, _ = limits[check]
    return lo <= round(value, 2) <= hi
