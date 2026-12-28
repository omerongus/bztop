"""Shapes and the Sprite part list.

Coordinates are game px (1152x648 layout). +X is forward, +Y is the vehicle's right-hand side.
A part is a polygon with a top height `z`, a material and a bevel width. Later parts are drawn over earlier ones.
"""
import math

from shapely import affinity
from shapely.geometry import LineString, Polygon
from shapely.ops import unary_union


def poly(points):
    return Polygon(points)


def rect(x0, y0, x1, y1, cut=0):
    """Rectangle, optionally with cut corners."""
    if cut <= 0:
        return Polygon([(x0, y0), (x1, y0), (x1, y1), (x0, y1)])
    c = cut
    return Polygon([(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c),
                    (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)])


def ngon(cx, cy, r, n=8, rot=None):
    rot = math.pi / n if rot is None else rot
    return Polygon([(cx + r * math.cos(rot + math.tau * i / n), cy + r * math.sin(rot + math.tau * i / n))
                    for i in range(n)])


def circ(cx, cy, r):
    return ngon(cx, cy, r, 28, 0)


def flip(shape):
    """Mirror to the other side of the centre line."""
    return affinity.scale(shape, 1, -1, origin=(0, 0))


def sym(half):
    """Half outline (y >= 0, front to back) -> full mirrored polygon."""
    return Polygon(half + [(x, -y) for x, y in reversed(half) if y != 0])


def turn(shape, degrees, about=(0, 0)):
    return affinity.rotate(shape, degrees, origin=about)


def blob(cx, cy, rx, ry, rnd, n=34, amp=0.16):
    """Irregular rock-like outline."""
    ph = [rnd.random() * math.tau for _ in range(4)]

    def f(a):
        return 1 + amp * (math.sin(2 * a + ph[0]) * .8 + math.sin(3 * a + ph[1]) * .6
                          + math.sin(5 * a + ph[2]) * .35 + math.sin(9 * a + ph[3]) * .2)
    pts = []
    for i in range(n):
        a = i / n * math.tau
        pts.append((cx + rx * f(a) * math.cos(a) + rnd.uniform(-.02, .02) * rx,
                    cy + ry * f(a) * math.sin(a) + rnd.uniform(-.02, .02) * rx))
    return Polygon(pts)


class Sprite:
    """An ordered list of parts, plus where its fans and headlights are."""

    def __init__(self, radius, pivot_z=0):
        self.radius = radius
        self.pivot_z = pivot_z      # height of the turret ring, for *_top sprites
        self.parts = []
        self.lines = []             # (index in draw order, LineString): panel seams
        self.rivets = []            # (index in draw order, x, y)
        self.fans = []              # (x, y, radius): lit in team colour, light the ground
        self.nose = []              # (x, y): headlight positions
        self.glows = []             # (x, y, radius, colour, amount): light on the ground. colour: warm or team

    def add(self, shape, z, mat, bevel=1.2, **flags):
        self.parts.append(dict(shape=shape, z=z, mat=mat, bevel=bevel, **flags))

    def both(self, shape, z, mat, bevel=1.2, **flags):
        self.add(shape, z, mat, bevel, **flags)
        self.add(flip(shape), z, mat, bevel, **flags)

    def lamp(self, shape, z, kind='tlight'):
        """Small light. kind: tlight (team, bright), tcoil (team, deep), eye (green), white, amber, heat (orange)."""
        self.add(shape, z, kind, .3, lamp=True)

    def line(self, points):
        self.lines.append((len(self.parts), LineString(points)))

    def rivet(self, *points, both=False):
        for x, y in points:
            self.rivets.append((len(self.parts), x, y))
            if both:
                self.rivets.append((len(self.parts), x, -y))

    def enlarge(self, k):
        """Scale the plan about the origin. Heights stay as they are."""
        for p in self.parts:
            p['shape'] = affinity.scale(p['shape'], k, k, origin=(0, 0))
        self.lines = [(i, affinity.scale(line, k, k, origin=(0, 0))) for i, line in self.lines]
        self.rivets = [(i, x * k, y * k) for i, x, y in self.rivets]
        self.fans = [(x * k, y * k, r * k) for x, y, r in self.fans]
        self.nose = [(x * k, y * k) for x, y in self.nose]
        self.glows = [(x * k, y * k, r * k, c, a) for x, y, r, c, a in self.glows]
        return self

    @property
    def breathes(self):
        """Whether its glow swells and fades (palette.BREATH) instead of staying still."""
        return any(p['mat'] == 'glowhide' for p in self.parts)

    def silhouette(self):
        return unary_union([p['shape'].buffer(.01) for p in self.parts if p['mat'] not in ('scorch', 'soil')])
