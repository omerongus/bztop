"""Units. Read references/ship-rules.md before adding one.

Every function returns a Sprite. Hulls and turrets are separate because they turn separately:
the turret ring sits at 0,0 and the gun stays on (or within 2 px of) the centre line.
"""
import math

from .geometry import Sprite, circ, flip, ngon, poly, rect, sym, turn
from .kit import coils, drum, exhaust, eye, fan, headlight, hopper, lightbar, oddfan, pipe


def scout_hull():
    """Needle: long nose, swept pods behind."""
    s = Sprite(17)
    pipe(s, -14, -9.6)
    exhaust(s, -12, 10.6, 9, 6.6, 7)
    s.add(flip(poly([(9, 4), (7, 7.4), (-2, 13.6), (-11, 14.6), (-15.6, 12.4), (-15.6, 4)])), 7, 'hull', 1.3)
    s.add(poly([(9, 4), (7, 7.6), (-2, 15), (-10, 16.6), (-14.4, 14), (-14.4, 4)]), 7.4, 'hull', 1.3)
    s.add(flip(poly([(8, 5), (6.4, 7), (-0.6, 11.8), (1, 5)])), 8.4, 'team', 0.6)
    s.add(poly([(8, 5), (6.4, 7.2), (0.4, 12), (1.6, 5)]), 8.8, 'team', 0.6)
    s.add(flip(poly([(-11, 13.6), (-14.8, 12), (-14.8, 6), (-12, 6)])), 8.4, 'team', 0.5)
    fan(s, -6.6, -9.4, 4, 7.8, 0.4)
    oddfan(s, -6, 10.4, 4.5, 8.6, 0.1)
    s.add(sym([(31, 0.7), (22, 2.7), (9, 4.4), (-11, 5), (-16, 3)]), 10, 'hull', 1.3)
    s.add(sym([(28, 0.7), (21.6, 2), (13, 3.2), (11, 3.2)]), 11, 'team', 0.6)
    s.add(rect(-15, -3, -9.6, 3, 0.5), 10.8, 'dark', 0.5)
    for i in range(3):
        s.add(rect(-14 + i * 1.5, -2.2, -13.2 + i * 1.5, 2.2), 11.2, 'heat', 0.2)
    headlight(s, 30, 0, 11.4, 1.1)
    return s


def scout_top():
    """The sensor dish outweighs the gun."""
    s = Sprite(17)
    s.pivot_z = 10
    s.add(rect(4, -0.9, 14.6, 0.9), 13, 'steel', 0.8)
    s.add(poly([(7, -2.6), (3, -4.2), (-5, -4.2), (-7, -2), (-7, 3), (-3, 4.6), (4, 3.6), (7, 1.8)]), 14, 'hull', 1)
    eye(s, 1.4, -2.2, 5.6, 1.8, 15)
    s.add(circ(-4.4, -5, 4.5), 15.6, 'steel', 1.3)
    s.add(circ(-4.4, -5, 2.9), 14.8, 'dark', 0.5)
    s.add(circ(-4.4, -5, 1.1), 16.4, 'amber', 0.3)
    lightbar(s, -6.6, 0.2, 4, 15, 1.6)
    return s


def light_hull():
    """Small all-rounder: two big side fans, round tub."""
    s = Sprite(21)
    pipe(s, -17, -13)
    exhaust(s, -15, 14, 10, 7)
    s.add(flip(poly([(13, 8), (19, 11), (17.4, 17), (12, 20.4), (-12, 20.4), (-18, 17), (-18, 8)])), 8, 'hull', 1.4)
    s.add(poly([(13, 8), (18, 11), (16.4, 17), (11, 20.8), (-9, 21.6), (-16.6, 18), (-18, 8)]), 8, 'hull', 1.4)
    s.add(flip(poly([(18, 11.4), (16.6, 16.6), (11.6, 19.6), (9, 19.6), (9, 9)])), 9.4, 'team', 0.7)
    s.add(poly([(17, 11.4), (15.4, 16.6), (10.6, 19.8), (9, 19.8), (9, 9)]), 9.4, 'team', 0.7)
    s.add(flip(poly([(-9.6, 9), (-9.6, 19.6), (-12, 19.6), (-17, 16.6), (-17, 9)])), 9.4, 'team', 0.7)
    fan(s, -0.4, -14, 5.3, 9, 0.2)
    oddfan(s, -1.6, 14.6, 5.9, 9.8, 0.6)
    s.add(sym([(21, 5), (16, 8.6), (-16, 9.4), (-20, 7)]), 11, 'hull', 1.4)
    s.line([(12, -8.6), (12, 8.6)])
    eye(s, 14, -6, 16.6, -2.4, 12.6)
    s.add(rect(-19, -6.6, -11.4, 6.6, 0.7), 12, 'dark', 0.6)
    for i in range(3):
        s.add(rect(-18 + i * 2, -5.4, -17 + i * 2, 5.4), 12.6, 'heat' if i % 2 else 'steel', 0.2)
    s.lamp(flip(rect(-6, 19.2, 5, 20.4)), 9.8)
    s.add(rect(3, 19.8, 10, 23.8, 0.6), 10.4, 'tarp', 1)
    headlight(s, 19, -14)
    s.add(circ(0, 0, 9), 12, 'dark', 0.6)
    return s


def light_top():
    """Round cast turret, long thin gun."""
    s = Sprite(21)
    s.pivot_z = 13
    s.add(rect(8, -1.3, 32, 1.3), 17, 'steel', 1.2)
    s.add(rect(29.6, -2.1, 34, 2.1, 0.4), 17.6, 'dark', 0.7)
    coils(s, 18, 23, 1.9, 2, 18)
    s.add(rect(-13.6, -4, -7, 6, 0.8), 17, 'rust', 0.9)
    s.add(ngon(0, -0.4, 9, 14), 20, 'hull', 2)
    s.add(poly([(8, -3), (4.6, -7), (-2, -8.4), (-2, -4.4), (5, -2)]), 21, 'team', 0.6)
    s.add(poly([(8, 2.4), (4.6, 6.4), (0, 7.8), (0, 4), (5, 1.8)]), 21, 'team', 0.6)
    s.add(circ(-2.4, 3.4, 3.1), 22, 'dark', 0.6)
    s.add(circ(-2.4, 3.4, 2), 22.8, 'steel', 0.5)
    eye(s, 2, -1.6, 4.6, 0.6, 22)
    lightbar(s, -8, -5.4, 1, 21.4, 2)
    return s


def heavy_hull():
    """Broad slab hull, four fans, spaced armour on one bow only."""
    s = Sprite(27)
    s.add(rect(-31, -20, -25, -13.5, 1), 6, 'dark', 0.8)
    s.add(rect(-36, 12, -25, 22, 1.8), 9, 'rust', 1.4)
    s.add(rect(-37.4, 14, -35, 20), 6, 'amber', 0.3)
    s.add(rect(-32.2, -19, -30, -14.4), 5, 'amber', 0.3)
    s.add(flip(poly([(22, 10), (28.5, 14), (27.5, 20.5), (22, 24.5), (-22, 24.5), (-27, 21), (-27, 10)])), 8, 'hull', 1.5)
    s.add(poly([(20, 10), (25, 13), (24, 20), (19, 23), (-2, 23), (-5, 28), (-23, 28), (-28, 23.5), (-28, 10)]), 8, 'hull', 1.5)
    s.add(flip(poly([(27.6, 14.6), (26.6, 20.2), (21.8, 23.6), (19, 23.6), (19, 11)])), 9.4, 'team', 0.7)
    s.add(poly([(-3.6, -10.8), (5, -10.8), (6.4, -21.4), (-5, -21.4)]), 9.2, 'team', 0.6)
    s.add(poly([(-4, 10.8), (4.4, 10.8), (4.4, 22), (-1.6, 22), (-5.6, 18)]), 9.2, 'team', 0.6)
    s.add(ngon(-15, 19, 9.4, 8), 10, 'rust', 1.2)
    fan(s, -15, 19, 6.8, 10.4, 0.3)
    fan(s, 11.4, 16.6, 4.6, 9, 0.7)
    fan(s, 12.6, -17.6, 4.9, 9, 0.1)
    fan(s, -11.4, -17.6, 4.9, 9, 0.9)
    s.add(turn(rect(24, 11.4, 31.6, 24.6, 0.9), -9, (27, 18)), 12, 'rust', 1)
    s.add(turn(rect(25.6, 13.4, 27.4, 22.8), -9, (27, 18)), 13, 'steel', 0.5)
    s.add(rect(-5, -29, 7, -23.8, 0.8), 11, 'tarp', 1.2)
    s.add(rect(-17, -28.4, -7, -23.8, 0.6), 10.4, 'dark', 0.8)
    s.add(rect(-15.4, -27.6, -8.6, -24.8), 11, 'steel', 0.4)
    s.add(sym([(30, 3.5), (23, 10.6), (-24, 11.6), (-27.6, 9)]), 11, 'hull', 1.4)
    s.line([(18, -11), (18, 11)])
    s.line([(-11.6, -11.4), (-11.6, 11.4)])
    s.add(rect(19, -8, 24.6, -2.6, 0.6), 12.4, 'dark', 0.5)
    s.lamp(rect(22, -7.2, 24, -3.4), 12.9, 'eye')
    s.add(rect(19, 1.6, 25, 7, 0.5), 12.2, 'team', 0.6)
    s.add(rect(-26, -9, -13, 3, 0.8), 12, 'dark', 0.6)
    for i in range(6):
        s.add(rect(-25 + i * 1.95, -8, -24 + i * 1.95, 2), 12.6, 'heat' if i % 2 else 'steel', 0.2)
    s.add(circ(-19, 7.4, 3.6), 14, 'steel', 1.4)
    s.add(circ(-19, 7.4, 1.8), 12, 'amber', 0.3)
    s.lamp(flip(rect(8.4, 22.9, 18.6, 24.1)), 9.8)
    s.lamp(flip(poly([(27, 15), (29, 15), (28.2, 19.8), (26.2, 19.8)])), 10.4, 'white')
    s.lamp(rect(8, 21.6, 15, 22.8), 9.8)
    s.rivet((20, 9.2), (16, 9.8), both=True)
    s.add(circ(0, 0, 11.4), 12, 'dark', 0.6)
    s.nose = [(28, -17)]
    return s


def heavy_top():
    """Long gun, bins and searchlight on one side."""
    s = Sprite(27)
    s.pivot_z = 13
    s.add(rect(14, -1.9, 41, 1.9), 17, 'steel', 1.7)
    s.add(rect(22, -2.8, 28, 2.8, 0.4), 17.8, 'rust', 1.2)
    s.add(rect(39, -3.2, 45.6, 3.2, 0.6), 17.8, 'dark', 0.9)
    for i in range(3):
        s.add(rect(29.6 + i * 2.6, -2.5, 30.9 + i * 2.6, 2.5), 18.2, 'tlight', 0.2, lamp=True)
    s.add(rect(-22, -9, -12, 1, 1), 17, 'dark', 0.7)
    s.add(rect(-21, -8, -15, -3.4, 0.4), 18, 'rust', 0.6)
    s.add(rect(-21, -2.8, -15, 0.2, 0.4), 18, 'tarp', 0.8)
    s.add(rect(-8, 8, 8, 14.6, 1), 17, 'dark', 0.9)
    s.add(rect(-6.6, 10, 6.6, 13.6, 0.6), 18.4, 'rust', 0.7)
    s.add(poly([(16, -3.4), (6, -10.8), (-7, -11.8), (-14.6, -8), (-15, 5), (-10, 9.4), (4, 10.4), (12, 7), (16, 3.4)]), 20, 'hull', 1.5)
    s.add(poly([(14.4, -3.6), (5.6, -9.8), (-6, -10.6), (-6, -6.6), (5, -3.6)]), 21, 'team', 0.6)
    s.add(poly([(14, 3.6), (11, 6), (3.6, 9), (-2, 8.8), (-2, 5), (6, 3.4)]), 21, 'team', 0.6)
    s.add(circ(-5, 2.6, 4.2), 22, 'dark', 0.7)
    s.add(circ(-5, 2.6, 2.9), 22.8, 'hull', 0.6)
    s.lamp(rect(4, -1.6, 7, 1.4), 22, 'eye')
    s.add(rect(-14, -5.6, -11.6, 3, 0.4), 21, 'bone', 0.1)
    s.lamp(rect(-14, -6, -11.6, 3.4, 0.4), 21.4)
    s.add(circ(10.4, 9.6, 2.6), 20.6, 'dark', 0.6)
    s.lamp(circ(10.8, 9.6, 1.6), 21, 'white')
    s.rivet((10, -5.2), (1, -8))
    return s


def rocket_hull():
    """Missile truck: slim cab nose, big lifter at the back."""
    s = Sprite(25)
    pipe(s, -16, -17)
    exhaust(s, -15, 18, 10, 7.4)
    s.both(poly([(17, 7), (22, 10.4), (20.6, 17), (15, 20.6), (-12, 21), (-18, 17.6), (-18, 7)]), 8, 'hull', 1.4)
    s.both(poly([(21, 10.8), (19.8, 16.6), (14.6, 19.8), (12.6, 19.8), (12.6, 8)]), 9.4, 'team', 0.7)
    s.both(poly([(-5.6, 8), (-5.6, 20), (-11.6, 20), (-17, 17), (-17, 8)]), 9.4, 'team', 0.7)
    fan(s, 4.4, -14.4, 5, 9, 0.2)
    fan(s, 4.4, 14.4, 5, 9, 0.8)
    s.add(sym([(26, 4.4), (19, 8.4), (-18, 9.6), (-24, 8)]), 11, 'hull', 1.4)
    s.add(rect(17, -7, 24, 0, 1), 14, 'hull', 1)
    eye(s, 20.8, -6, 23, -1, 14.8)
    s.add(rect(17, 1.4, 23, 6.4, 0.5), 12.4, 'team', 0.6)
    s.add(ngon(-23, 0, 9.8, 8), 11.6, 'rust', 1.3)
    fan(s, -23, 0, 7, 12, 0.4)
    s.lamp(flip(rect(-4, 20, 6, 21.2)), 9.8)
    s.add(rect(-12, 20, -3, 24.6, 0.7), 10.6, 'rust', 0.9)
    headlight(s, 21.6, -14)
    s.add(circ(0, 0, 9.4), 12, 'dark', 0.6)
    return s


def rocket_top():
    """Open rack, four warheads past the nose, carried to one side."""
    s = Sprite(25)
    s.pivot_z = 13
    s.add(rect(-12, -8, 17, 13, 1.2), 17, 'dark', 1)
    s.add(rect(-13, -13.6, 3, -7, 1), 19, 'hull', 1.2)
    s.add(rect(-11.6, -12.4, -4, -8.4, 0.5), 20, 'team', 0.6)
    eye(s, -1.6, -12, 1.4, -8.6, 20)
    for i in range(4):
        y = -4.6 + i * 5
        s.add(rect(-13, y - 2, 19, y + 2, 0.5), 21, 'hull' if i != 2 else 'rust', 1.9)
        s.add(poly([(19, y - 1.9), (28, y - 0.6), (28, y + 0.6), (19, y + 1.9)]), 21, 'bone', 1)
        s.add(poly([(25, y - 1.1), (31, y), (25, y + 1.1)]), 21.2, 'heat', 0.4)
        s.add(rect(-14.4, y - 1.2, -12.6, y + 1.2), 19, 'pit', 0.1)
    s.add(rect(-7, -7.4, -4, 13.4, 0.3), 23.4, 'steel', 0.5)
    s.add(rect(9, -7.4, 12.6, 13.4, 0.3), 23.4, 'team', 0.5)
    lightbar(s, -12.2, -6.8, 13, 23, 2.2)
    return s


def assault_hull():
    """Breacher: wider than long, full-width ram plate."""
    s = Sprite(28)
    pipe(s, -20, -20)
    exhaust(s, -18, 21, 11, 9)
    s.add(flip(poly([(13, 10), (17, 14), (17, 26), (12, 29), (-15, 29), (-21, 25), (-21, 10)])), 8, 'hull', 1.6)
    s.add(poly([(13, 10), (17, 14), (17, 26), (12, 29.4), (-12, 30.4), (-20, 26), (-21, 10)]), 8, 'hull', 1.6)
    s.both(poly([(16, 14.4), (16, 25.6), (11.6, 28), (9.4, 28), (9.4, 11)]), 9.4, 'team', 0.7)
    s.both(rect(-20, 11, -13, 24, 0.8), 9.4, 'team', 0.7)
    fan(s, -1.6, -19.6, 6.6, 9, 0.2)
    oddfan(s, -2, 20, 7.2, 10, 0.5)
    s.both(poly([(12, 5), (12, 9), (22, 12), (22, 8)]), 10, 'steel', 0.9)
    s.add(poly([(20, -29), (25, -31), (30, -24), (31, 0), (30, 24), (25, 31), (20, 29), (23, 22), (24, 0), (23, -22)]), 13, 'steel', 1.7)
    s.add(rect(22.4, -19, 29.4, -6, 0.6), 14.4, 'rust', 0.8)
    s.add(rect(22.8, 8, 29.2, 20, 0.6), 14.4, 'team', 0.8)
    s.rivet((26, -3), (26, 3), (26, -22.6), (26, 23))
    s.add(sym([(19, 9), (14, 12), (-16, 13), (-23, 10)]), 11, 'hull', 1.5)
    s.add(rect(-22, -9, -13, 9, 0.8), 12, 'dark', 0.6)
    for i in range(4):
        s.add(rect(-21 + i * 2, -7.6, -20 + i * 2, 7.6), 12.6, 'heat' if i % 2 else 'steel', 0.2)
    s.lamp(flip(rect(-12, 27.8, 8, 29.2)), 9.8)
    s.add(rect(-10, -33, 2, -28, 0.8), 11, 'rust', 1)
    headlight(s, 30.4, -27, 14)
    headlight(s, 30.4, 27, 14)
    s.add(circ(0, 0, 13), 12, 'dark', 0.6)
    return s


def assault_top():
    """Short fat mortar barrel, machine gun on one shoulder."""
    s = Sprite(28)
    s.pivot_z = 13
    s.add(rect(8, -5.4, 24, 5.4, 1), 18, 'steel', 3)
    s.add(rect(19, -6.4, 25.4, 6.4, 1.2), 19.4, 'dark', 1.6)
    s.add(rect(23.8, -4, 26, 4), 18, 'heat', 0.3)
    s.add(rect(4, 10.6, 23, 12.4), 18, 'steel', 0.8)
    s.add(rect(-3, 9, 8, 14.6, 0.8), 19, 'dark', 1)
    s.add(poly([(13, -7), (8, -12.6), (-9, -13.4), (-14, -9), (-14, 8), (-9, 11), (9, 10.4), (13, 7)]), 20, 'hull', 1.8)
    s.add(poly([(12, -7), (7.6, -11.6), (-3, -12.2), (-3, -7.4), (8, -6)]), 21.2, 'team', 0.7)
    s.add(rect(-3, 3.6, 9, 9.4, 0.8), 21.2, 'team', 0.7)
    s.add(rect(-19, -9, -13, 2, 0.8), 18, 'rust', 1)
    s.add(circ(-5, -2.6, 4.4), 22.6, 'dark', 0.7)
    s.add(circ(-5, -2.6, 3), 23.4, 'rust', 0.7)
    eye(s, 4, -3.6, 7.4, 0, 22)
    lightbar(s, -13, -6, 7, 21.6)
    return s


def sentry_hull():
    """Guard post: three pods, no nose, looks every way."""
    s = Sprite(21)
    for i, a in enumerate((60, 180, 300)):
        c, q = (math.cos(math.radians(a)), math.sin(math.radians(a)))
        s.add(turn(rect(4, -3.4, 15, 3.4, 0.6), a), 8, 'dark', 0.9)
        x, y = (15.6 * c, 15.6 * q)
        if i == 1:
            oddfan(s, x, y, 6, 10, 0.2)
        else:
            s.add(ngon(x, y, 7.6, 8), 9, 'hull', 1.3)
            fan(s, x, y, 5, 9.6, 0.5)
        s.add(turn(poly([(22, -5.4), (26.6, -3), (26.6, 3), (22, 5.4)]), a), 9.6, 'team', 0.8)
        s.lamp(turn(rect(24.6, -2, 25.8, 2), a), 10.4)
    s.add(rect(-6, -19, 6, -9, 1), 9.4, 'tarp', 1.2)
    s.add(rect(-4.4, -17.6, 4.4, -14.6, 0.5), 10.4, 'rust', 0.6)
    s.add(ngon(0, 0, 11.6, 6, 0), 11, 'hull', 1.5)
    s.add(circ(0, 0, 8.4), 12, 'dark', 0.6)
    return s


def sentry_top():
    """Twin machine guns, watch-eye on a side mast."""
    s = Sprite(21)
    s.pivot_z = 13
    s.both(rect(4, 2.6, 22, 4.2), 18, 'steel', 0.8)
    s.both(rect(12, 2.1, 16, 4.7, 0.3), 18.6, 'dark', 0.6)
    s.both(rect(20, 2.1, 23.6, 4.7, 0.3), 18.6, 'dark', 0.6)
    s.add(poly([(8, -6), (2, -8), (-6, -6.6), (-8.4, 0), (-6, 7), (3, 8), (8, 6)]), 20, 'hull', 1.5)
    s.add(poly([(7, 1.4), (7, 5.4), (2.6, 7), (-3, 6.4), (-3, 1.4)]), 21, 'team', 0.6)
    s.add(rect(-12, 2, -6.6, 9, 0.8), 19, 'rust', 0.9)
    s.add(circ(-1.6, -6.6, 4), 23, 'dark', 0.8)
    s.lamp(circ(-0.8, -6.6, 2.3), 23.6, 'eye')
    lightbar(s, -7.4, -4, 2.6, 21.2, 1.8)
    return s


def artillery_hull():
    """Long and narrow, braced legs spread behind."""
    s = Sprite(26)
    s.add(poly([(-20, -8), (-16, -12), (-38, -25), (-41, -21)]), 7, 'steel', 1.2)
    s.add(poly([(-20, 8), (-16, 12), (-38, 25), (-41, 21)]), 7, 'steel', 1.2)
    s.add(turn(rect(-45, -27, -38, -18, 0.8), -30, (-41, -23)), 8, 'hazard', 0.9)
    s.add(turn(rect(-45, 18, -38, 27, 0.8), 30, (-41, 23)), 8, 'hazard', 0.9)
    s.both(poly([(22, 7), (27, 9.6), (25.6, 15.4), (21, 18), (-18, 18), (-23, 15), (-23, 7)]), 8, 'hull', 1.4)
    s.both(poly([(26, 10), (24.8, 15), (20.6, 17), (18.6, 17), (18.6, 8)]), 9.4, 'team', 0.7)
    s.both(poly([(-3.6, 8), (4.4, 8), (5, 17), (-4.4, 17)]), 9.4, 'team', 0.6)
    exhaust(s, -20, 0, 9, 8, 9)
    fan(s, 11.6, -12.6, 4.1, 9, 0.1)
    fan(s, 11.6, 12.6, 4.1, 9, 0.5)
    fan(s, -11.4, -12.6, 4.1, 9, 0.8)
    oddfan(s, -11.4, 13, 4.5, 9.8, 0.3)
    s.add(sym([(28, 4), (23, 7.4), (-20, 8), (-25, 6)]), 11, 'hull', 1.3)
    s.add(rect(17, -20.6, 27, -12, 1), 12.6, 'hull', 1)
    eye(s, 24, -19, 26, -13.6, 13.6)
    s.add(rect(-6, 17.4, 10, 23.4, 0.8), 10.6, 'tarp', 0.9)
    for i in range(4):
        s.add(rect(-4.6 + i * 3.6, 18.6, -2.6 + i * 3.6, 22.6, 0.4), 12, 'scrap2', 0.8)
    s.lamp(flip(rect(-8, 16.8, 5, 18)), 9.8)
    headlight(s, 26.4, 13)
    s.add(circ(0, 0, 8.4), 12, 'dark', 0.6)
    return s


def artillery_top():
    """The gun is the ship."""
    s = Sprite(26)
    s.pivot_z = 13
    s.add(rect(6, -2.6, 52, 2.6), 19, 'steel', 2.3)
    s.add(rect(10, -4, 26, 4, 0.6), 20, 'hull', 1.8)
    coils(s, 29, 39, 3.1, 3, 20.4)
    s.add(rect(50, -4.4, 58, 4.4, 0.9), 20, 'dark', 1.2)
    s.add(rect(52.4, -4.4, 53.6, 4.4), 18, 'pit', 0.1)
    s.add(rect(0, 4.6, 24, 6.8, 0.4), 19, 'steel', 0.9)
    s.add(rect(-21, -4.6, -6, 4.6, 1), 20, 'dark', 1.5)
    s.add(rect(-25, -6.4, -19, 6.4, 1), 21, 'rust', 1.2)
    s.add(poly([(10, -5), (4, -8.4), (-8, -8), (-10, -4), (-10, 7), (-4, 11), (6, 10.6), (10, 7)]), 21.4, 'hull', 1.5)
    s.add(poly([(9, -5), (3.6, -7.6), (-3, -7.4), (-3, -3.4), (8, -3.4)]), 22.2, 'team', 0.6)
    s.add(poly([(8.6, 5), (5.4, 9.6), (-2, 9.8), (-2, 5)]), 22.2, 'team', 0.6)
    s.add(rect(-3, -2.4, 9, 3, 0.4), 23.4, 'dark', 0.9)
    eye(s, -7.8, 5.6, -4.6, 8.2, 22.8)
    lightbar(s, -10.2, -6.6, 4, 22.8, 2)
    return s


def harvester_hull():
    """Toothed jaw in front, open hopper, cab and crane on opposite sides."""
    s = Sprite(28)
    s.add(rect(-33, -20, -27, -14, 1), 6, 'dark', 0.8)
    s.add(rect(-34, -18.8, -32.4, -15.2), 5, 'amber', 0.2)
    s.add(rect(-37, 13, -27, 22, 1.6), 9, 'rust', 1.3)
    s.add(rect(-38.4, 15, -36, 20), 6, 'amber', 0.3)
    s.add(flip(poly([(13, 10), (17, 13), (16, 20.6), (11, 23.6), (-24, 23.6), (-29, 20.6), (-29, 10)])), 8, 'hull', 1.5)
    s.add(poly([(13, 10), (17, 13), (16, 20), (11, 23), (-5, 23), (-8, 27.4), (-25, 27.4), (-30, 23), (-30, 10)]), 8, 'hull', 1.5)
    s.add(flip(poly([(16, 13.4), (15.2, 20), (10.8, 22.6), (9.6, 22.6), (9.6, 11)])), 9.2, 'team', 0.6)
    s.add(poly([(16, 13.4), (15, 19.4), (10.8, 22), (9.2, 22), (9.2, 11)]), 9.2, 'team', 0.6)
    s.add(flip(poly([(-10.8, 11), (-3.4, 11), (-2.6, 20.4), (-11.6, 20.4)])), 9.2, 'team', 0.6)
    s.add(poly([(-8, 11), (-2.6, 11), (-2.6, 22), (-6, 22), (-8.6, 18)]), 9.2, 'team', 0.6)
    s.add(ngon(-18, 18.6, 8.8, 8), 10, 'rust', 1.2)
    fan(s, -18, 18.6, 6.3, 10.4, 0.4)
    fan(s, 3, 16.6, 4.6, 9, 0.8)
    fan(s, 3, -17, 4.7, 9, 0.6)
    fan(s, -17.6, -17, 4.7, 9, 0.1)
    s.both(poly([(8, 6), (8, 10), (24, 15.4), (24, 11.4)]), 9, 'steel', 0.7)
    drum(s, 23, -18.5, 18.5)
    s.add(rect(22, 18.6, 36, 23, 0.6), 11, 'steel', 0.8)
    s.add(flip(poly([(-23.6, 11), (-28.2, 11), (-28.2, 20), (-24.4, 22.4), (-23.6, 22.4)])), 9.2, 'team', 0.6)
    s.add(rect(3, -1, 14, 3, 0.5), 12.4, 'team', 0.6)
    s.add(rect(23, -22, 35, -18.6, 0.6), 11, 'rust', 0.8)
    s.add(sym([(16, 7), (12, 11), (-25, 11.4), (-29.6, 8.6)]), 11, 'hull', 1.3)
    hopper(s, -27, -10.6, 0, 7.6, 5)
    s.add(rect(-18, -10, -16.8, 7), 14.6, 'dark', 0.4)
    s.add(rect(3, -13, 15, -2, 1), 17, 'hull', 1)
    s.add(rect(4, -12, 9.4, -3, 0.4), 17.8, 'team', 0.5)
    s.lamp(rect(12, -12, 14.2, -3), 17.6, 'eye')
    s.add(circ(6, 5.4, 4), 14, 'dark', 0.8)
    s.add(turn(rect(4, 4, 27, 6.8), 14, (6, 5.4)), 18, 'hazard', 0.8)
    s.add(circ(27, 10.6, 2.4), 17, 'steel', 0.8)
    s.lamp(flip(rect(-1.6, 22, 9, 23.2)), 9.8)
    s.lamp(flip(rect(-24, 22, -12.6, 23.2)), 9.8)
    s.lamp(rect(-29, -6, -27.4, 4), 14.8)
    s.lamp(rect(21.4, -16, 23.2, -11.6), 11, 'white')
    s.add(circ(12.6, 1.6, 1.5), 17, 'amber', 0.4)
    s.nose = [(23, -14)]
    return s


def constructor_hull():
    """Mobile crane: stabiliser feet, girders on the bed, long boom off one side."""
    s = Sprite(27)
    pipe(s, -21, -14)
    exhaust(s, -20, 15, 11, 8.4)
    for sx, sy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        x = 15 if sx > 0 else -17
        s.add(rect(x - 1.8, sy * 14 - 14 if sy < 0 else 14, x + 1.8, sy * 14 if sy < 0 else 28), 7, 'steel', 0.9)
        s.add(rect(x - 4.6, sy * 28 - 3.4, x + 4.6, sy * 28 + 3.4, 1.4), 8.4, 'hazard', 0.9)
    s.add(flip(poly([(16, 8), (20, 11), (19, 17), (14, 20), (-17, 20), (-22, 17), (-22, 8)])), 8.6, 'hull', 1.5)
    s.add(poly([(16, 8), (20, 11), (19, 17), (14, 20), (-17, 20.6), (-22, 17), (-22, 8)]), 8.6, 'hull', 1.5)
    s.both(poly([(19, 11.4), (18.2, 16.6), (13.6, 19.2), (10, 19.2), (10, 9)]), 9.8, 'team', 0.7)
    s.both(poly([(-12.6, 9), (-12.6, 19.2), (-16.6, 19.2), (-21, 16.6), (-21, 9)]), 9.8, 'team', 0.7)
    fan(s, -1.6, -14.6, 5.6, 9.4, 0.1)
    oddfan(s, -1.6, 15, 6.2, 10.2, 0.7)
    s.add(sym([(23, 6), (19, 9.4), (-21, 10), (-26, 8)]), 11, 'hull', 1.4)
    s.add(poly([(22, -0.4), (22, 5.6), (18.6, 8.4), (13, 8.4), (13, -0.4)]), 12.2, 'team', 0.6)
    s.add(rect(-25.4, -8.6, 3, 8.6, 0.8), 12, 'dark', 0.7)
    s.add(rect(-29, -7.4, 0, -4.4), 14, 'scrap2', 0.8)
    s.add(rect(-27, -3.4, 1.6, -0.8), 14.4, 'steel', 0.8)
    s.add(rect(-30, 0.2, -1, 3), 14, 'scrap', 0.8)
    s.add(turn(rect(-25, 3.6, -7, 7.4), 3, (-14, 6)), 15, 'steel', 0.6)
    s.add(rect(-19, -8.4, -17.4, 8.4), 15.4, 'dark', 0.4)
    s.add(rect(8, -11, 20, -1, 1), 17, 'hull', 1)
    s.add(rect(9, -10, 13.6, -2, 0.4), 17.8, 'team', 0.5)
    eye(s, 16.4, -9.4, 18.6, -2.4, 18)
    s.add(circ(6, 4.6, 5.2), 16, 'dark', 0.9)
    A = 27
    s.add(turn(rect(-6, 2.2, 50, 7, 0.5), A, (6, 4.6)), 21, 'hazard', 1.1)
    s.add(turn(rect(-9, 0.6, 1, 8.6, 0.8), A, (6, 4.6)), 21.6, 'rust', 1.1)
    c, q = (math.cos(math.radians(A)), math.sin(math.radians(A)))
    x, y = (6 + 44 * c, 4.6 + 44 * q)
    s.add(circ(x, y, 4), 22, 'dark', 1)
    s.add(circ(x, y, 2.2), 23, 'white', 0.4, lamp=True)
    s.add(circ(10.6, -12.8, 1.7), 18, 'amber', 0.4)
    s.lamp(flip(rect(-9, 18.8, 5, 20)), 10.2)
    lightbar(s, -26.6, -5, 5, 12.6, 1.8)
    headlight(s, 19.6, -14)
    return s


def pilot_hull():
    """On foot."""
    s = Sprite(6, 40)
    s.add(poly([(1, -4.6), (3, -3), (3, 3), (1, 4.6), (-2, 4.6), (-3.4, 2.6), (-3.4, -2.6), (-2, -4.6)]), 5, 'hull', 1)
    s.add(rect(-5.4, -2.4, -2, 2.4, 0.6), 6, 'rust', 0.7)
    s.add(rect(1, 2.6, 10, 4.2), 6, 'steel', 0.5)
    s.add(circ(0.4, 0, 2.9), 8, 'team', 1.1)
    s.add(rect(1.6, -1.6, 3.4, 1.6), 8.6, 'eye', 0.1, lamp=True)
    return s


def minelayer_hull():
    """Worked example, made only from the rules: it works behind itself, so the tool is at the back."""
    s = Sprite(24)
    s.both(poly([(16, 7), (21, 10), (19.6, 16.4), (14, 19.6), (-12, 19.6), (-17, 16.4), (-17, 7)]), 8, 'hull', 1.4)
    s.both(poly([(20, 10.4), (18.8, 16), (13.6, 18.8), (11.4, 18.8), (11.4, 8)]), 9.4, 'team', 0.7)
    s.add(flip(poly([(-6, 8), (-6, 18.8), (-11.6, 18.8), (-16, 16), (-16, 8)])), 9.4, 'team', 0.7)
    fan(s, 3, -13.6, 4.8, 9, 0.2)
    oddfan(s, 2.4, 14, 5.4, 9.8, 0.6)
    exhaust(s, -4, 22.6, 10, 6, 9)
    s.add(sym([(23, 4), (17, 8), (-10, 9.4), (-14, 8)]), 11, 'hull', 1.4)
    s.add(poly([(-12, -9), (-12, 9), (-30, 13), (-36, 12), (-36, -12), (-30, -13)]), 9, 'dark', 1)
    s.add(rect(-38, -13, -33.6, 13, 0.8), 10.4, 'hazard', 0.9)
    for i, (x, y) in enumerate(((-18, -5), (-18, 5), (-28, -6.6), (-28, 0.2), (-28, 7))):
        s.add(circ(x, y, 3.4 if i > 1 else 3.8), 12, 'steel' if i != 3 else 'rust', 1.2)
        s.add(circ(x, y, 1.4), 13.4, 'heat', 0.4)
    s.add(rect(6, -8, 16, 1.6, 1), 16, 'hull', 1)
    s.add(rect(7, -7, 11, 0.6, 0.4), 16.8, 'team', 0.5)
    eye(s, 13, -6.6, 15, 0.2, 17)
    s.add(circ(9.6, 5, 1.7), 14, 'amber', 0.4)
    s.lamp(flip(rect(-5, 18.4, 5, 19.6)), 9.8)
    fan(s, -6, 0, 3.2, 12, 0.3)
    headlight(s, 20.4, -13)
    return s


# key: (name, hull, top or None, headings to export)
UNITS = {
    'scout': ('Scout', scout_hull, scout_top, 32),
    'light': ('Light Tank', light_hull, light_top, 32),
    'heavy': ('Heavy Tank', heavy_hull, heavy_top, 32),
    'rocket': ('Rocket Tank', rocket_hull, rocket_top, 32),
    'assault': ('Assault Tank', assault_hull, assault_top, 32),
    'sentry': ('Sentry', sentry_hull, sentry_top, 32),
    'artillery': ('Artillery', artillery_hull, artillery_top, 32),
    'harvester': ('Harvester', harvester_hull, None, 32),
    'constructor': ('Constructor', constructor_hull, None, 32),
    'pilot': ('Pilot', pilot_hull, None, 16),
}
EXAMPLES = {'minelayer': ('Minelayer (example, not in the game)', minelayer_hull, None, 32)}
