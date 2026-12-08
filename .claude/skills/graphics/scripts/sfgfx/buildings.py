"""Buildings. Read references/building-rules.md before adding one.

The thing in the middle shows what the building does. +X is the front: where units come out or drive in.
Mobile buildings have two forms. Packed: fans lit, everything folded, headlights on. Deployed: fans dark, open, working.
Both forms are drawn in 32 headings, because they can deploy facing any way.
"""
from shapely.ops import unary_union

from .geometry import Sprite, circ, ngon, poly, rect, sym, turn
from .kit import (arm, arrow, barrels, bin_round, chimney, exhaust, eye, fan, grille, headlight, junk, lightbar, oddfan,
                  plates, slab)


def lifters(s, corners, r, z, lit):
    """Big corner fans of a mobile building. The last one is the odd replacement."""
    for i, (x, y) in enumerate(corners):
        odd = i == len(corners) - 1
        q = r * 1.18 if odd else r
        s.add(ngon(x, y, q * 1.62, 8), z - 3, 'hull', 1.5)
        s.add(ngon(x, y, q * 1.36, 8), z - .6, 'rust' if odd else 'team', 1.2)
        fan(s, x, y, q, z, i * .4, dead=not lit)


# ---------------------------------------------------------------- Foundry: round, with a furnace for a heart


def foundry():
    """Deployed. Scrap goes in at the side, glows in the furnace, cools as ingots. Ramp in front. The biggest thing you own."""
    s = Sprite(80)
    s.add(rect(-72, -34, -54, -14, 2), 8, 'dark', 1.4)
    s.add(rect(-74, 10, -54, 36, 3), 10, 'rust', 1.8)
    lifters(s, [(44, -48), (-46, -48), (-46, 48), (44, 49)], 10, 13, False)
    s.add(ngon(-2, 0, 60, 16), 12, 'deck', 1.8)
    for x in (-44, -20):
        s.line([(x, -46), (x, 46)])
    plates(s, -2, 0, 54, 4, (8, 40), 13.2, ['team'], 45)
    # ramp
    s.add(rect(38, -21, 86, 21, 2), 8, 'dark', 1)
    for y in (-12, 12):
        s.add(rect(40, y - 1.2, 85, y + 1.2), 9, 'steel', .5)
    arrow(s, 50, 0, 8, 8.6)
    arrow(s, 67, 0, 8, 8.6)
    for y in (-22.4, 22.4):
        s.add(rect(38, y - 3, 72, y + 3, 1), 15, 'hull', 1.2)
        for i in range(3):
            s.lamp(rect(41 + i * 11, y - 1, 47 + i * 11, y + 1), 16)
    # furnace
    s.add(ngon(-19, 0, 33, 12), 22, 'dark', 1.8)
    s.add(ngon(-19, 0, 30, 12), 26, 'hull', 2.2)
    plates(s, -19, 0, 25, 8, (6, 13), 28, ['team', 'team', 'rust', 'team', 'team', 'team', 'team', 'hull'], 22)
    s.add(circ(-19, 0, 20), 32, 'steel', 2)
    s.add(circ(-19, 0, 17), 20, 'pit', .6)
    s.add(circ(-19, 0, 15.4), 16, 'ember', 2)
    s.add(circ(-19, 0, 11), 16.4, 'heat', 1)
    s.add(circ(-19, 0, 6), 16.8, 'molten', 1)
    for a in (0, 60, 120):
        s.add(turn(rect(-36, -1.1, -2, 1.1), a, (-19, 0)), 28, 'dark', .4)
    s.add(circ(-19, 0, 4), 29, 'dark', .8)
    # pour channel and cooling ingots
    s.add(rect(20, -25, 38, 25, 2), 14, 'dark', 1.2)
    for i, y in enumerate((-18, -6, 6, 18)):
        s.add(rect(24, y - 4, 35, y + 4, .8), 16.5, ('rust', 'heat', 'heat', 'steel')[i], 1)
    s.add(rect(8, -5, 24, 5, 1), 24, 'steel', 1.2)
    s.lamp(rect(9, -1.8, 25, 1.8), 25, 'molten')
    # scrap intake
    s.add(rect(-40, -60, 8, -38, 2), 20, 'hazard', 1.3)
    s.add(rect(-37, -57, 5, -41, 1), 10, 'pit', .5)
    junk(s, 90, -36, -56.4, 4.4, -41.6, 12, 9, 1.4, 4.4)
    s.add(poly([(-23, -40), (-13, -40), (-15, -18), (-25, -18)]), 27, 'dark', .8)
    for i in range(4):
        s.add(rect(-23.4 - i * .4, -38 + i * 5, -14.4 - i * .4, -35.6 + i * 5), 28, 'scrap' if i % 2 else 'steel', .4)
    # stacks and clutter on the other side only
    chimney(s, -24, 47, 8)
    chimney(s, -5, 48, 6.4)
    s.add(rect(8, 34, 22, 54, 1.4), 20, 'hull', 1.2)
    s.add(rect(10, 36, 20, 43, .5), 21, 'team', .6)
    eye(s, 11, 46, 19, 49, 21.4)
    barrels(s, -58, -10, 1, 4, 3, 17)
    s.glows += [(94, 0, 62, 'warm', .9), (-12, 0, 95, 'warm', .35), (-16, -66, 40, 'warm', .5)]
    s.glows += [(50 * i, 50 * j, 44, 'team', .5) for i in (-1, 1) for j in (-1, 1)]
    return s.enlarge(1.06)


def foundry_packed():
    """Moving. Furnace lid shut so only slits glow, ramp folded up on the nose."""
    s = Sprite(70)
    s.add(rect(-66, -32, -50, -14, 2), 8, 'dark', 1.4)
    s.add(rect(-67.6, -28, -65, -18), 6, 'amber', .3)
    s.add(rect(-72, 10, -50, 34, 3), 10, 'rust', 1.8)
    s.add(rect(-74, 15, -71, 29), 6, 'amber', .3)
    lifters(s, [(36, -40), (-36, -40), (-36, 40), (36, 41)], 11, 13, True)
    s.add(ngon(-2, 0, 50, 16), 12, 'deck', 1.8)
    plates(s, -2, 0, 43, 4, (7, 26), 13.4, ['team'], 45)
    s.add(ngon(-12, 0, 31, 12), 24, 'hull', 2.4)
    plates(s, -12, 0, 25, 8, (7, 14), 27, ['team', 'hull', 'rust', 'hull'], 22)
    s.add(circ(-12, 0, 17.6), 31, 'steel', 1.8)
    for i in range(6):
        s.add(turn(poly([(-10, -1.4), (4, -6.8), (4, 6.8), (-10, 1.4)]), i * 60 + 30, (-12, 0)), 32.4, 'dark', .7)
    for i in range(6):
        s.lamp(turn(rect(-8, -.8, 4, .8), i * 60, (-12, 0)), 32.6, 'molten')
    s.add(circ(-12, 0, 4.4), 34, 'steel', 1)
    # folded ramp: the same floor, rails and arrow
    s.add(rect(20, -21, 50, 21, 2), 18, 'hull', 1.6)
    s.add(rect(22, -18, 46, 18, 1), 20, 'dark', 1)
    for y in (-12, 12):
        s.add(rect(23, y - 1.2, 45, y + 1.2), 21, 'steel', .5)
    arrow(s, 28, 0, 8, 20.6)
    s.add(poly([(48, -20), (58, -14), (58, 14), (48, 20)]), 17, 'hull', 1.6)
    eye(s, 52, -10, 55.4, 10, 18.6)
    s.add(rect(-28, -52, 2, -42, 1.4), 16, 'hazard', 1.1)
    s.add(rect(-26, 42, 4, 52, 1.4), 16, 'tarp', 1.6)
    headlight(s, 55, -21, 14, 2.6)
    headlight(s, 55, 21, 14, 2.6)
    return s.enlarge(1.10)


# ---------------------------------------------------------------- Factory: long open bay with a half-built tank in it


def half_tank(s, x, z):
    """A tank on the line: bare frame, empty fan holes, one plate and no turret yet."""
    s.both(rect(x - 20, 8, x + 20, 20, 3), z, 'steel', 1.2)
    for q in (-10, 10):
        s.both(circ(x + q, 14, 4.8), z - 3, 'pit', .4)
    s.add(poly([(x + 13, -20), (x + 20, -17), (x + 20, -11), (x + 13, -8)]), z + 1, 'team', .8)
    s.add(sym([(x + 24, 4), (x + 17, 8.4), (x - 18, 8.4), (x - 21, 6)]), z + 3, 'hull', 1.5)
    s.add(circ(x, 0, 6.2), z, 'pit', .6)


def factory():
    """Deployed. Roof open, tank on the line, torches working."""
    s = Sprite(72)
    s.add(rect(-74, -26, -58, -8, 2), 8, 'dark', 1.4)
    s.add(rect(-80, 6, -58, 28, 3), 10, 'rust', 1.8)
    lifters(s, [(40, -46), (-44, -46), (-44, 46), (40, 47)], 9, 13, False)
    s.add(rect(-62, -44, 56, 44, 6), 12, 'deck', 1.6)
    s.add(rect(-38, -25, 74, 25, 2), 7, 'dark', 1)
    for y in (-13, 13):
        s.add(rect(-36, y - 1.2, 73, y + 1.2), 8, 'steel', .5)
    half_tank(s, -9, 11)
    arrow(s, 38, 0, 8, 7.6)
    arrow(s, 55, 0, 8, 7.6)
    # bay walls with the roof folded back over them
    for side in (-1, 1):
        y0, y1 = sorted((side * 25, side * 43))
        s.add(rect(-42, y0, 54, y1, 2), 28, 'hull', 2)
        for i in range(4):
            x = -38 + i * 23
            s.add(rect(x, y0 + 2.6, x + 19, y1 - 2.6, .8), 30, 'team' if (i, side) not in ((1, 1), (3, -1)) else 'rust', 1)
        for i in range(9):
            s.lamp(rect(-36 + i * 12, side * 23.6 - .9, -30 + i * 12, side * 23.6 + .9), 9)
    s.add(rect(-62, -30, -40, 30, 3), 32, 'hull', 2.4)
    grille(s, -58, -46, -24, -4, 34, 6)
    chimney(s, -51, 10, 6.4, 46)
    s.add(rect(-58, 19, -44, 27, .8), 34, 'team', .8)
    s.add(rect(20, -45, 28, 45, 1), 40, 'hazard', 1.3)
    s.add(rect(17, -14, 31, 0, 1.4), 43, 'dark', 1.2)
    arm(s, -24, -27, 11, 62, 34)
    arm(s, 8, 27, 11, 236, 34)
    # spare barrels down one side only
    s.add(rect(-34, 45, 22, 57, 1.4), 9, 'dark', 1)
    for i in range(4):
        s.add(rect(-32 + i * 2, 46.6 + i * 2.6, 18 - i * 3, 48.6 + i * 2.6), 12, 'steel' if i != 2 else 'rust', .9)
    eye(s, 46, -38, 51, -30, 31)
    s.glows += [(86, 0, 60, 'warm', .8), (0, -54, 70, 'team', .5), (0, 60, 70, 'team', .5)]
    return s


def factory_packed():
    """Moving. Roof shut, gantry stowed along the spine."""
    s = Sprite(66)
    s.add(rect(-70, -24, -56, -8, 2), 8, 'dark', 1.4)
    s.add(rect(-71.6, -20, -69, -12), 6, 'amber', .3)
    s.add(rect(-78, 6, -56, 28, 3), 10, 'rust', 1.8)
    s.add(rect(-80, 11, -77, 23), 6, 'amber', .3)
    lifters(s, [(36, -36), (-40, -36), (-40, 36), (36, 37)], 10, 13, True)
    s.add(rect(-58, -34, 58, 34, 5), 13, 'deck', 1.6)
    s.add(rect(-52, -27, 50, 27, 3), 28, 'hull', 2.6)
    for side in (-1, 1):
        y0, y1 = sorted((side * 4, side * 24))
        for i in range(4):
            x = -48 + i * 24
            s.add(rect(x, y0, x + 21.6, y1, 1), 30, 'team' if (i, side) not in ((1, 1), (2, -1)) else 'rust' if side > 0 else 'hull', 1.1)
    s.add(rect(-50, -3, 46, 3, .6), 33, 'hazard', 1)
    s.add(poly([(50, -24), (62, -18), (62, 18), (50, 24)]), 18, 'hull', 1.8)
    eye(s, 55, -13, 59, 13, 19.6)
    s.add(rect(-30, 35, 14, 44, 1.2), 12, 'dark', 1)
    for i in range(3):
        s.add(rect(-28 + i * 2, 36.4 + i * 2.6, 11 - i * 3, 38.4 + i * 2.6), 14, 'steel', .9)
    headlight(s, 60, -22, 15, 2.6)
    headlight(s, 60, 22, 15, 2.6)
    return s


# ---------------------------------------------------------------- fixed buildings


def gun_tower():
    """Bunker ring of mismatched armour."""
    s = Sprite(27)
    slab(s, ngon(0, 0, 29, 6, 0).exterior.coords[:-1])
    plates(s, 0, 0, 21, 6, (4.6, 22), 10, ['team', 'hull', 'team', 'rust', 'team', 'hull'], 30)
    s.add(ngon(0, 0, 16.4, 12), 6, 'dark', .8)
    for i in range(6):
        s.lamp(turn(circ(25.4, 0, 1.5), i * 60), 7)
    s.add(turn(rect(-34, -7, -22, 7, 1), 30), 9, 'tarp', 1.4)
    s.add(turn(rect(-33, -5, -28, 1, .6), 30), 11, 'rust', .8)
    s.glows += [(0, 0, 50, 'team', .62)]
    return s


def gun_tower_top():
    """Twin long guns, ammo drum on one shoulder."""
    s = Sprite(27, 10)
    s.both(rect(6, 2.4, 34, 5), 17, 'steel', 1.2)
    s.both(rect(15, 1.8, 21, 5.6, .4), 18, 'dark', .9)
    s.both(rect(32, 1.8, 38, 5.6, .5), 18, 'dark', .7)
    s.add(circ(-3, 12.4, 6), 18, 'rust', 1.6)
    s.add(circ(-3, 12.4, 2.4), 19.4, 'dark', .6)
    s.add(poly([(14, -7), (7, -11.4), (-9, -11.4), (-13, -8), (-13, 6), (-8, 10), (7, 9), (14, 6.6)]), 20, 'hull', 1.5)
    s.add(poly([(13, -7), (6.6, -10.4), (-4, -10.4), (-4, -5.4), (9, -5.4)]), 21, 'team', .7)
    s.add(rect(-3, 2.4, 9, 7.6, .6), 21, 'team', .7)
    eye(s, 2, -3, 6.4, .6, 21.8)
    lightbar(s, -12, -6.6, 5, 21.4)
    return s


def scrap_silo():
    """Three open bins of scrap on a three-lobed pad. You can see what's in store."""
    s = Sprite(38)
    bins = ((-13, -12, 18), (20, -9, 12.4), (3, 21, 13))
    pad = unary_union([ngon(x, y, r + 8, 10) for x, y, r in bins]).buffer(3).buffer(-3).simplify(.5)
    slab(s, pad.exterior.coords[:-1])
    for (x, y, r), a, n in zip(bins, (-195, -75, 25), (4, 3, 3)):
        for i in range(n):
            s.add(turn(rect(x + r + 2.4, y - 6, x + r + 6.4, y + 6, .6), a + i * 42, (x, y)), 6, 'team', .8)
    bin_round(s, *bins[0], 3)
    bin_round(s, *bins[1], 5, 'rust')
    bin_round(s, *bins[2], 8, fill=.6)
    s.add(turn(rect(17, 20, 46, 27, .8), 18, (20, 23)), 20, 'hazard', 1.1)
    for i in range(5):
        s.add(turn(rect(18 + i * 5.4, 21.6, 20.6 + i * 5.4, 25.4), 18, (20, 23)), 21, 'scrap' if i % 2 else 'steel', .4)
    s.add(rect(-31, 12, -15, 25, 1.4), 16, 'hull', 1.3)
    for i in range(3):
        s.lamp(rect(-28.4 + i * 4.2, 16, -25.4 + i * 4.2, 21), 17.4, 'amber')
    s.glows += [(0, 0, 62, 'team', .5), (48, 32, 26, 'warm', .6)]
    return s


def tech_center():
    """Big listening dish hanging off one corner, green dome, humming racks, aerials."""
    s = Sprite(42)
    slab(s, [(-36, -30), (-30, -36), (10, -36), (16, -30), (16, 4), (36, 4), (40, 8), (40, 30), (34, 36), (-30, 36), (-36, 30)])
    for i, y in enumerate((-40, -34, -28)):
        s.add(rect(-50 + i * 5, y, -26, y + 1.6), 24, 'steel', .6)
        s.lamp(circ(-50 + i * 5, y + .8, 1.5), 25, 'amber')
    s.add(rect(-33, -32, 12, 32, 3), 18, 'hull', 2)
    s.add(rect(-31, -24, -8, -15, .8), 19.4, 'team', .9)
    s.add(rect(-9, 19, 9, 30, .8), 19.4, 'team', .9)
    s.add(rect(-31, 19, -12, 30, .8), 19.4, 'rust', .9)
    s.add(circ(-13, 2, 13.6), 22, 'steel', 1.6)
    s.lamp(circ(-13, 2, 11), 25, 'eye')
    for a in (0, 45, 90, 135):
        s.add(turn(rect(-24.6, 1.2, -1.4, 2.8), a, (-13, 2)), 26, 'dark', .4)
    s.add(circ(-13, 2, 3.6), 27, 'dark', .8)
    s.add(circ(25, -17, 23), 36, 'steel', 2)
    s.add(circ(25, -17, 20.4), 30, 'dark', 3.6)
    plates(s, 25, -17, 15, 6, (4.4, 9), 31, ['team', 'dark'])
    s.add(circ(25, -17, 8), 29, 'hull', 2.4)
    for a in (30, 150, 270):
        s.add(turn(rect(25, -17.9, 45, -16.1), a, (25, -17)), 38, 'steel', .4)
    s.lamp(circ(25, -17, 3), 41, 'amber')
    s.add(rect(16, 13, 37, 32, 1), 14, 'dark', 1)
    for i in range(4):
        s.add(rect(18 + i * 4.6, 15, 20.6 + i * 4.6, 30), 16, 'steel', .5)
        s.lamp(rect(18.4 + i * 4.6, 17 + i % 3 * 3.4, 20.2 + i * 4.6, 21 + i % 3 * 3.4), 16.6, 'eye')
    lightbar(s, -34.6, -12, 14, 18.6, 2.2)
    s.glows += [(-30, 0, 48, 'team', .62), (10, 40, 40, 'team', .5)]
    return s


def repair_depot():
    """Open dock with two arms over an empty space: something goes here."""
    s = Sprite(46)
    slab(s, rect(-42, -40, 42, 40, 6).exterior.coords[:-1])
    s.add(rect(-24, -25, 46, 25, 2), 5.4, 'deck', 1)
    for x, y, i, j in ((-18, -19, 1, 1), (36, -19, -1, 1), (-18, 19, 1, -1), (36, 19, -1, -1)):
        s.add(poly([(x, y), (x + 11 * i, y), (x + 11 * i, y + 2.8 * j), (x + 2.8 * i, y + 2.8 * j), (x + 2.8 * i, y + 11 * j), (x, y + 11 * j)]),
              6, 'bone', .1, decal=True)
    for y0, y1 in ((-40, -26), (26, 40)):
        s.add(rect(-38, y0, 34, y1, 2), 17, 'hull', 1.8)
    s.add(rect(-34, -38, -12, -28, .8), 18.4, 'team', .9)
    s.add(rect(-8, -38, 30, -28, .8), 18.4, 'team', .9)
    s.add(rect(-10, 28, 30, 38, .8), 18.4, 'team', .9)
    s.add(rect(-34, 28, -14, 38, .8), 18.4, 'rust', .9)
    s.add(rect(-42, -26, -25, 26, 2), 20, 'hull', 2)
    grille(s, -39, -29, -10, 10, 22, 5)
    eye(s, -38, -21, -30, -16, 21.6)
    s.lamp(circ(-34, 18, 3), 21.6, 'eye')
    arm(s, -16, -30, 30, 48, 30, width=5)
    arm(s, 20, 31, 25, 232, 30, width=5)
    barrels(s, -8, 44.4, 5, 1, 3.4, 8)
    for i in range(5):
        for y in (-24, 24):
            s.lamp(rect(-18 + i * 13, y - 1, -12 + i * 13, y + 1), 6.4)
    s.glows += [(54, 0, 46, 'warm', .8), (0, -42, 44, 'team', .6), (0, 46, 44, 'team', .6)]
    return s


def mine():
    """Small, round, pronged. The centre light is the warning."""
    s = Sprite(8)
    for i in range(4):
        s.add(turn(rect(4, -1.4, 9.4, 1.4, .3), 45 + i * 90), 3, 'steel', .6)
    s.add(circ(0, 0, 6.4), 4, 'dark', 1.4)
    s.add(circ(0, 0, 4.2), 5, 'rust', .9)
    s.lamp(circ(0, 0, 3), 5.6, 'tcoil')
    s.glows += [(0, 0, 17, 'team', .55)]
    return s


def power_plant():
    """Worked example, made only from the rules: a bare glowing coil in the middle, cooling fans round it, cables off one side."""
    s = Sprite(38)
    slab(s, ngon(0, 0, 37, 8).exterior.coords[:-1])
    for i in range(4):
        x, y = circ(0, 0, 25).exterior.coords[[4, 11, 18, 25][i]]
        s.add(ngon(x, y, 8.6, 8), 12, 'hull' if i != 2 else 'rust', 1.4)
        fan(s, x, y, 5.6, 13, i * .3, dead=True)
    plates(s, 0, 0, 30, 4, (6, 20), 11, ['team'])
    s.add(circ(0, 0, 15), 18, 'dark', 1.6)
    for r, m in ((12.6, 'amber'), (9.4, 'dark'), (7.4, 'amber'), (4.2, 'steel')):
        s.add(circ(0, 0, r), 24, m, .8)
    for a in (45, 135):
        s.add(turn(rect(-15, -1.6, 15, 1.6), a), 26, 'steel', .7)
    s.add(rect(14, 26, 34, 40, 1.4), 14, 'hull', 1.3)
    s.add(rect(16, 28, 32, 33, .5), 15, 'team', .7)
    for i in range(3):
        s.add(turn(rect(31, 33 + i * 2.8, 52 - i * 3, 34.6 + i * 2.8), 12, (31, 35)), 8, ('rust', 'tarp', 'steel')[i], .8)
    return s


EXAMPLES = {'power_plant': ('Power Plant (example, not in the game)', power_plant, None, 1)}

# key: (name, base, turning top or None, headings to export)
BUILDINGS = {
    'foundry': ('Foundry', foundry, None, 32),
    'foundry_packed': ('Foundry, packed', foundry_packed, None, 32),
    'factory': ('Factory', factory, None, 32),
    'factory_packed': ('Factory, packed', factory_packed, None, 32),
    'gun_tower': ('Gun Tower', gun_tower, gun_tower_top, 1),
    'scrap_silo': ('Scrap Silo', scrap_silo, None, 1),
    'tech_center': ('Tech Center', tech_center, None, 1),
    'repair_depot': ('Repair Depot', repair_depot, None, 1),
    'mine': ('Mine', mine, None, 1),
}
