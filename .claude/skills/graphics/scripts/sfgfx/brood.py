"""The Brood: aliens born of bio-metal (the scrap itself). Drafts for review, not in the game yet.

Look: dark glossy chitin ('char', 'dark'), bone spines, bio-metal veins ('scrap', amber) and team-coloured
glow sacs ('tcoil', 'tlight') where tanks have fans. No fans, no headlights, no exhausts: they glide on a
cushion of bio-metal. Legs are thin, tapering and splayed; the head is long and smooth, with no eyes, only a
glowing mouth. Everything is curved or leaf-shaped; there are almost no right angles.
"""
import math

from shapely import affinity
from shapely.ops import unary_union

from .geometry import Sprite, circ, flip, ngon, poly, rect, sym, turn



def tube(s, pts, w0, w1, z, mat='char', bevel=None):
    """Curved limb or tail: circles along a path that taper from half-width w0 to w1, joined into one shape."""
    n = len(pts)
    parts = []
    for i in range(n - 1):
        ra = w0 + (w1 - w0) * i / (n - 1)
        rb = w0 + (w1 - w0) * (i + 1) / (n - 1)
        parts.append(unary_union([circ(*pts[i], ra), circ(*pts[i + 1], rb)]).convex_hull)
    s.add(unary_union(parts), z, mat, bevel if bevel is not None else min(w0, 1.6) * .5)


def skull(s, x, y, length, width, z, mat='char'):
    """Long smooth dome with a pointed snout (front is +X), swept back like an elongated skull."""
    s.add(poly([(x + length, y), (x + length * .62, y - width * .55), (x + length * .1, y - width), (x - length * .55, y - width * .62),
                (x - length * .62, y), (x - length * .55, y + width * .62), (x + length * .1, y + width), (x + length * .62, y + width * .55)]), z, mat, width * .3)


def jaws(s, x, y, length, gap, z, mat='bone'):
    """Two curved mandibles. Used as the weapon and the mouth."""
    for k in (-1, 1):
        tube(s, [(x, y + k * gap), (x + length * .5, y + k * gap * 1.5), (x + length, y + k * gap * .4)], 1.2, .3, z, mat, .3)


def vein(s, pts, z, kind='tlight'):
    """Team-coloured vein: the glow runs along the body."""
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        dx, dy = x1 - x0, y1 - y0
        n = math.hypot(dx, dy) or 1
        nx, ny = -dy / n * .55, dx / n * .55
        s.add(poly([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)]), z, kind, .2, lamp=True)


def weak_sac(s, x, y, r, z):
    """Soft glowing dorsal sac: the visible weak point. The only thing that lights the ground."""
    s.fans.append((x, y, r * 1.8))
    s.add(circ(x, y, r * 1.25), z, 'char', r * .25)
    s.add(circ(x, y, r), z + .4, 'tcoil', r * .4)
    s.lamp(circ(x - r * .25, y - r * .25, r * .38), z + 1, 'tlight')


def legs(s, specs, z=5, w=1.6, mat='dark'):
    w *= 1.3
    """Jointed legs: (root_x, root_y, knee_x, knee_y, foot_x, foot_y) on the +Y side, mirrored."""
    for rx, ry, kx, ky, fx, fy in specs:
        for k in (1, -1):
            tube(s, [(rx, k * ry), (kx, k * ky), (fx, k * fy)], w, w * .3, z, mat, .4)


def ribs(s, xs, half, z, back=-28, length=None):
    """Paired curved ribs across the back, swept toward the tail."""
    for x in xs:
        for k in (1, -1):
            tube(s, [(x, k * half * .15), (x - 1, k * half * .6), (x + back * .1, k * half * 1.0)], 1.0, .5, z, 'bone', .3)



def spine(s, x, y, length, ang, w, z, mat='bone'):
    a = math.radians(ang)
    ca, sa = math.cos(a), math.sin(a)
    s.add(poly([(x - sa * w, y + ca * w), (x + ca * length, y + sa * length), (x + sa * w, y - ca * w)]), z, mat, w * .3)


def branch(s, root, tips, z):
    """Vein that forks: from one root to several tips."""
    for t in tips:
        vein(s, [root, t], z)


def claw(s, x, y, k, z, size=1.0):
    """Raptor forelimb: thick upper arm, forearm folding forward, hooked bone claw. k = +1 right, -1 left."""
    tube(s, [(x, k * y), (x + 5 * size, k * (y + 6 * size)), (x + 13 * size, k * (y + 5 * size))], 2.6 * size, 1.4 * size, z, 'dark', .8)
    s.add(poly([(x + 12 * size, k * (y + 6.4 * size)), (x + 21 * size, k * (y + 3.4 * size)), (x + 13 * size, k * (y + 2.8 * size))]), z + .6, 'bone', .4)


def skitter_hull():
    """Scout. From above you can tell it is fast because it is a low arrowhead: pointed skull, six thin legs, whip tail."""
    s = Sprite(17)
    legs(s, ((9, 3, 14, 8, 10, 15), (3, 3.4, 6, 10, 2, 17), (-3, 3.4, -3, 10, -9, 17), (-9, 3, -12, 8, -18, 13)), 5, 1.3)
    tube(s, [(-13, 0), (-21, 1.5), (-28, -2), (-34, 1.5)], 2.6, .5, 7, 'char')
    s.add(sym([(12, 2.6), (4, 6.2), (-6, 6.6), (-14, 3), (-15, 0)]), 8, 'dark', 1.6)
    ribs(s, (3, -4, -10), 6, 9)
    skull(s, 17, 0, 13, 4, 10)
    s.add(poly([(30, 0), (24, -1.4), (24, 1.4)]), 11.4, 'tlight', .3, lamp=True)
    s.add(sym([(7, 0), (3, 4.6), (-6, 5.2), (-13, 2.4), (-13, 0)]), 11, "team", .8)
    branch(s, (-2, 0), [(5, 4), (-7, 4.6), (-7, -4.6), (5, -4)], 11.6)
    weak_sac(s, -8, 0, 2, 10.8)
    return s.enlarge(1.0)


def stalker_hull():
    """Light. Long thin hunter: mantis forearms folded forward, hooked tail raised to one side."""
    s = Sprite(21)
    legs(s, ((0, 5, 4, 10, -2, 18), (-8, 5, -10, 11, -17, 18), (-14, 4, -20, 8, -24, 15)), 5, 1.8)
    tube(s, [(-14, 0), (-22, -3), (-28, -11), (-25, -19), (-17, -21)], 4, .7, 7, 'char')
    s.add(poly([(-17, -21), (-24, -25), (-22, -16)]), 7.6, 'bone', .3)
    s.add(sym([(10, 3.4), (6, 7), (-4, 9), (-13, 6.4), (-18, 2), (-19, 0)]), 8, 'dark', 2)
    s.add(sym([(6, 3), (2, 5.2), (-8, 6), (-14, 2.6), (-14, 0)]), 10, 'dark', 1.4)
    claw(s, 9, 3.4, 1, 10.5, .9)
    claw(s, 9, 3.4, -1, 10.5, .9)
    ribs(s, (4, -3, -10), 8, 11)
    s.add(sym([(4, 0), (0, 4.4), (-8, 5), (-14, 2.4), (-14, 0)]), 11, 'team', .8)
    branch(s, (-6, 0), [(2, 3.6), (-12, 3), (-12, -3), (2, -3.6)], 11.6)
    weak_sac(s, -9, 0, 2.8, 11.6)
    return s


def stalker_top():
    """Head on a short neck; the open mouth glows in team colour and is the gun."""
    s = Sprite(21)
    s.pivot_z = 12
    tube(s, [(0, 0), (5, 0), (9, 0)], 2.4, 2, 15, 'char', 1)
    skull(s, 14, 0, 8.4, 4, 17)
    jaws(s, 20, 0, 8, 2.6, 17.4)
    s.add(poly([(28, 0), (22, -1.8), (22, 1.8)]), 18, 'tlight', .3, lamp=True)
    s.lamp(circ(18, 0, 1), 18.4, 'heat')
    return s


def brute_hull():
    """Heavy. Wide and low: overlapping plates, massive forelimbs with ram claws, a bone crest."""
    s = Sprite(27)
    legs(s, ((-2, 12, 0, 21, -4, 29), (-14, 12, -18, 21, -24, 28), (-24, 8, -30, 15, -34, 22)), 5, 3)
    tube(s, [(-26, 0), (-33, 3), (-40, -2)], 5, 1.2, 7, 'char')
    s.add(sym([(22, 6), (18, 14), (6, 21), (-10, 22), (-24, 15), (-30, 6), (-31, 0)]), 8, 'dark', 2.4)
    for i, x in enumerate((10, 0, -10, -20)):
        w = 19 - abs(x - 2) * .25
        s.add(sym([(x + 6, 1), (x + 4.6, w - 2), (x - 4, w - 3), (x - 5, 1)]), 10 + i * .5, 'steel' if i % 2 else 'dark', 1.8)
    claw(s, 14, 14, 1, 11, 1.5)
    claw(s, 14, 14, -1, 11, 1.5)
    s.add(sym([(34, 0), (28, 5), (20, 8), (16, 0)]), 12, 'bone', 2)
    s.add(sym([(30, 0), (25, 3), (19, 4), (17, 0)]), 13, 'char', 1)
    ribs(s, (6, -4, -14), 20, 13)
    s.add(sym([(8, 0), (4, 9), (-8, 13), (-20, 9), (-24, 0)]), 13.4, 'team', 1.2)
    branch(s, (-8, 0), [(6, 8), (-4, 14), (-18, 13), (-18, -13), (-4, -14), (6, -8)], 14)
    weak_sac(s, -10, 0, 3.4, 13)
    weak_sac(s, 6, 9, 2.2, 13)
    weak_sac(s, 6, -9, 2.2, 13)
    return s.enlarge(1.12)


def brute_top():
    """A swollen spore bulb on the back with a flared mouth: lobs spines. Short and fat, not a barrel."""
    s = Sprite(27)
    s.pivot_z = 15
    s.add(ngon(-1, 0, 11, 12), 21, 'char', 2.4)
    s.add(circ(4, 0, 7.4), 24, 'dark', 2)
    s.add(poly([(8, -6), (17, -8.6), (17, 8.6), (8, 6)]), 23, 'bone', 1.2)
    s.add(poly([(11, -3.6), (17, -4.6), (17, 4.6), (11, 3.6)]), 24, 'pit', .3)
    s.add(poly([(17.4, -2), (13, 0), (17.4, 2)]), 24.4, 'tlight', .2, lamp=True)
    for k in (1, -1):
        spine(s, -6, k * 5, 7, 180 - k * 40, 1.2, 25, 'bone')
    return s


def gorger_hull():
    """Harvester. A bloated slow bag full of glowing bio-metal; curved mandibles gather scrap."""
    s = Sprite(24)
    legs(s, ((8, 6, 12, 12, 7, 18), (-4, 8, -4, 15, -9, 20), (-15, 7, -19, 13, -23, 17)), 5, 2)
    s.add(sym([(10, 2.6), (4, 6), (-4, 10.6), (-15, 12), (-24, 8), (-27, 0)]), 8, 'dark', 2)
    s.add(circ(-9, 0, 11.4), 10, 'steel', 2.4)
    s.add(sym([(-1, 0), (-4, 9), (-12, 12), (-20, 8), (-22, 0)]), 10.6, 'team', 1)
    s.add(circ(-9, 0, 9), 12, 'scrap', 2.4)
    s.add(circ(-9, 0, 6), 13.4, 'scrap2', 1.6)
    s.add(circ(-11, 2, 2.6), 14.6, 'molten', .6)
    for k, (x, y) in enumerate(((-6, -3.4), (-13, 3), (-9, 4.6))):
        s.add(circ(x, y, 1.4 - k * .2), 14.8, 'core', .3)
    skull(s, 11, 0, 8, 3.6, 11)
    jaws(s, 16, 0, 11, 3.2, 12)
    s.add(poly([(14, -2), (22, 0), (14, 2)]), 9, 'pit', .3)
    s.add(poly([(20, 0), (15, -1.4), (15, 1.4)]), 12.4, 'tlight', .2, lamp=True)
    branch(s, (6, 0), [(-2, 6), (-2, -6)], 12.6)
    weak_sac(s, -23, 0, 2.2, 9)
    return s


BROOD = {
    'skitter': ('Skitter (Brood scout)', skitter_hull, None, 32),
    'stalker': ('Stalker (Brood light)', stalker_hull, stalker_top, 32),
    'brute': ('Brute (Brood heavy)', brute_hull, brute_top, 32),
    'gorger': ('Gorger (Brood harvester)', gorger_hull, None, 32),
}
