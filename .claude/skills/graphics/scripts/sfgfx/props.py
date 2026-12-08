"""Scrap piles, wrecks and rocks. Each takes a seed, so no two need to look alike."""
import math
import random

from .geometry import Sprite, blob, circ, ngon, poly, rect, sym, turn
from .kit import fan, junk


def scrap(seed=1, r=20, n=34):
    """Scrap pile. A few amber live cells make it findable in the dark."""
    s, rnd = Sprite(r), random.Random(seed)
    s.add(poly([(r * (.86 + .2 * rnd.random()) * math.cos(a / 18 * math.tau),
                 r * (.86 + .2 * rnd.random()) * math.sin(a / 18 * math.tau)) for a in range(18)]), 1.2, 'soil', 2)
    items = sorted(((r * .92 * rnd.random() ** .62, rnd.random() * math.tau) for _ in range(n)), reverse=True)
    f = r / 20
    for d, a in items:
        x, y = d * math.cos(a), d * math.sin(a)
        z, k, rot = 2 + 10 * (1 - d / r) + rnd.random() * 1.6, rnd.random(), rnd.uniform(0, 180)
        m = rnd.choice(['scrap', 'scrap', 'scrap2', 'steel', 'rust', 'rust', 'hull'])
        if k < .5:
            w, h = rnd.uniform(1.4, 4.4) * f, rnd.uniform(1, 2.4) * f
            p = rect(x - w, y - h, x + w, y + h, rnd.choice([0, .7]))
        elif k < .74:
            w = rnd.uniform(4, 8.5) * f
            p, m = rect(x - w, y - .6, x + w, y + .6), rnd.choice(['steel', 'scrap2', 'rust'])
        elif k < .92:
            q = rnd.uniform(2, 4) * f
            p = poly([(x - q, y - q * .6), (x + q, y - q * .3), (x + q * .3, y + q * .8)])
        else:
            q = rnd.uniform(2, 3.2) * f
            s.add(ngon(x, y, q, 9), z, 'scrap', .5)
            s.add(circ(x, y, q * .5), z - 2, 'pit', .2)
            continue
        s.add(turn(p, rot, 'center'), z, m, .45)
    for _ in range(5):
        d, a = r * .62 * rnd.random() ** .5, rnd.random() * math.tau
        x, y = d * math.cos(a), d * math.sin(a)
        s.lamp(turn(rect(x - 1.5, y - .8, x + 1.5, y + .8), rnd.uniform(0, 180), 'center'), 14, 'amber')
    return s


def wreck():
    """Burnt-out tank, worth scrap."""
    s = Sprite(27)
    s.add(poly([(22, 10), (27, 14), (25, 20), (18, 23), (-2, 22), (-5, 17), (0, 10)]), 5, 'char', 1.2)
    fan(s, 13, 16.6, 4.9, 5.6, .4, True)
    s.add(poly([(-27, -10), (-27, -20), (-21, -24), (4, -23), (9, -17), (5, -10)]), 5, 'char', 1.2)
    fan(s, -12, -17, 4.9, 5.6, .2, True)
    s.add(turn(poly([(8, -26), (24, -23), (26, -14), (16, -13)]), 18, 'center'), 4, 'rust', .8)
    s.add(poly([(-28, 14), (-14, 12), (-12, 20), (-24, 24)]), 4, 'char', 1)
    s.add(sym([(27, 3.5), (21, 10), (4, 11)]), 8, 'char', 1.2)
    s.add(poly([(5, 11), (0, 5), (4, 0), (-2, -6), (1, -11), (-24, -11), (-27, -8), (-27, 8), (-23, 11)]), 7, 'char', 1.2)
    s.add(rect(-24, -7, -12, 7, .6), 7.6, 'rust', .6)
    s.add(ngon(-4, 1, 8, 9), 3, 'pit', .6)
    s.add(ngon(-5, 1.4, 3.4, 7), 3, 'ember', 1)
    s.add(turn(sym([(34, 3), (24, 9), (12, 9), (8, 6)]), 28), 10, 'char', 1.2)
    s.add(turn(rect(32, -1.6, 52, 1.6), 40, (10, 4)), 7, 'steel', 1.4)
    junk(s, 22, -24, -22, 24, 22, 7, 4, 1, 2.6)
    return s


def rock(seed=1, r=40, squash=.75):
    s, rnd = Sprite(r), random.Random(seed)
    for _ in range(9):
        a, q = rnd.random() * math.tau, rnd.uniform(1.6, 5)
        s.add(ngon(r * 1.14 * math.cos(a), r * squash * 1.18 * math.sin(a), q, rnd.choice([5, 6, 7]), rnd.random()), 2.5, 'rock0', 1.2)
    s.add(blob(0, 0, r, r * squash, rnd), 6, 'rock0', r * .10)
    s.add(blob(-r * .04, -r * .05, r * .78, r * .78 * squash, rnd), 13, 'rock1', r * .11)
    for i in range(3):
        a, d = rnd.random() * math.tau, r * .26
        s.add(blob(d * math.cos(a), d * squash * math.sin(a), r * rnd.uniform(.28, .42), r * squash * rnd.uniform(.28, .42), rnd, 22),
              18 + i * 2.5, 'rock2', r * .09)
    return s


PROPS = {
    'scrap_large': ('Scrap pile, large', lambda: scrap(1, 21), None, 1),
    'scrap_medium': ('Scrap pile, medium', lambda: scrap(2, 17), None, 1),
    'scrap_small': ('Scrap pile, small', lambda: scrap(6, 13), None, 1),
    'wreck': ('Wreck', wreck, None, 8),
    'rock_large': ('Rock, large', lambda: rock(4, 52), None, 1),
    'rock_medium': ('Rock, medium', lambda: rock(2, 34), None, 1),
    'rock_small': ('Rock, small', lambda: rock(3, 22), None, 1),
}


def shell():
    s = Sprite(5)
    s.add(sym([(6, .8), (3, 1.5), (-5, 1.5)]), 4, 'bone', .6)
    s.lamp(rect(-9, -1.3, -4.6, 1.3), 4.2, 'amber')
    return s


def bullet():
    s = Sprite(4)
    s.lamp(rect(-5, -1, 5, 1), 4, 'amber')
    return s


def rocket():
    s = Sprite(8)
    s.both(poly([(-5, 1), (-9, 4), (-10, 4), (-8.4, 1)]), 4, 'steel', .4)
    s.add(rect(-9, -1.9, 4, 1.9), 5, 'hull', 1.2)
    s.add(sym([(10, .5), (4, 1.9)] + [(3.9, 1.9)]), 5, 'bone', .8)
    s.lamp(poly([(-9, -1.7), (-17, 0), (-9, 1.7)]), 4.6, 'heat')
    s.lamp(rect(-11.4, -1, -9, 1), 5, 'white')
    return s


def mortar_bomb():
    """Seen from above on its way over: draw it bigger at the top of its arc."""
    s = Sprite(6)
    s.add(circ(0, 0, 3.6), 5, 'steel', 1.8)
    s.both(poly([(-2.6, 1), (-7, 3.4), (-7, 1.6)]), 4, 'rust', .4)
    s.lamp(circ(.6, -.6, 1), 6, 'heat')
    return s


SHOTS = {
    'shell': ('Shell', shell, None, 32),
    'bullet': ('Bullet', bullet, None, 32),
    'rocket_shot': ('Rocket', rocket, None, 32),
    'mortar_bomb': ('Mortar bomb', mortar_bomb, None, 8),
}
PROPS.update(SHOTS)
