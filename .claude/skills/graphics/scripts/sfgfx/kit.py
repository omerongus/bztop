"""Shared kit. Build ships and buildings from these so they look like one army."""
import math
import random

from shapely.geometry import box

from .geometry import circ, flip, ngon, poly, rect, sym, turn


def fan(s, cx, cy, r, z, spin=0.0, dead=False):
    """Ducted lift fan sunk into armour. Everything that hovers has them."""
    if not dead:
        s.fans.append((cx, cy, r))
    s.add(circ(cx, cy, r * 1.18), z + .5, 'dark', r * .10)
    s.add(circ(cx, cy, r * 1.02), z - 4, 'pit' if dead else 'tcoil', .3)
    for i in range(6):
        a = spin + math.tau * i / 6
        b = a + .5
        s.add(poly([(cx + r * .2 * math.cos(a), cy + r * .2 * math.sin(a)),
                    (cx + r * .94 * math.cos(a), cy + r * .94 * math.sin(a)),
                    (cx + r * .94 * math.cos(b), cy + r * .94 * math.sin(b))]),
              z - 2.4, 'char' if dead else 'bladed', .4)
    s.add(rect(cx - r * 1.05, cy - .45, cx + r * 1.05, cy + .45), z + .2, 'dark', .3)
    s.add(circ(cx, cy, r * .30), z + .4, 'dark', r * .12)


def oddfan(s, x, y, r, z, spin=.3, n=8):
    """Repair: a bigger replacement fan with a rusty collar. One per ship."""
    s.add(ngon(x, y, r * 1.38, n), z - .4, 'rust', 1.2)
    fan(s, x, y, r, z, spin)


def pipe(s, x, y):
    """Standard exhaust, amber at the back."""
    s.add(rect(x - 6, y - 3, x, y + 3, .8), 6, 'dark', .8)
    s.add(rect(x - 7.2, y - 1.9, x - 5.4, y + 1.9), 5, 'amber', .2)


def exhaust(s, x, y, length=10, width=8, z=9):
    """Repair: a fat rusty exhaust. One per ship."""
    s.add(rect(x - length, y - width / 2, x, y + width / 2, width * .18), z, 'rust', 1.2)
    s.add(rect(x - length - 1.5, y - width * .3, x - length + .6, y + width * .3), z - 3, 'amber', .3)


def eye(s, x0, y0, x1, y1, z):
    """Green crew window or gun sight."""
    s.add(rect(x0 - .7, y0 - .7, x1 + .7, y1 + .7, .4), z - .4, 'dark', .3)
    s.lamp(rect(x0, y0, x1, y1), z, 'eye')


def lightbar(s, x, y0, y1, z, width=2.4):
    """Team-coloured bar. Put it across the back of a turret so its direction reads at game size."""
    s.lamp(rect(x, y0, x + width, y1, .3), z)


def headlight(s, x, y, z=10.4, r=1.8):
    s.lamp(rect(x - r * .6, y - r, x + r * .6, y + r), z, 'white')
    s.nose.append((x, y))


def coils(s, x0, x1, half, n, z):
    """Lit rings round a gun barrel."""
    for i in range(n):
        step = (x1 - x0) / n
        s.lamp(rect(x0 + i * step, -half, x0 + (i + .5) * step, half), z)


def grille(s, x0, x1, y0, y1, z, n, hot=True):
    """Engine deck slats, every other one glowing."""
    s.add(rect(x0 - 1, y0 - 1.2, x1 + 1, y1 + 1.2, .7), z - .6, 'dark', .6)
    step = (x1 - x0) / n
    for i in range(n):
        s.add(rect(x0 + i * step, y0, x0 + (i + .5) * step, y1), z, 'heat' if hot and i % 2 else 'steel', .2)


def junk(s, n, x0, y0, x1, y1, z, seed, lo=1.2, hi=3.2, mats=('scrap', 'scrap', 'scrap2', 'steel', 'rust')):
    """Loose scrap inside a box."""
    rnd = random.Random(seed)
    lim = box(x0, y0, x1, y1)
    for _ in range(n):
        x, y = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        w, h = rnd.uniform(lo, hi), rnd.uniform(lo * .45, hi * .5)
        p = turn(rect(x - w, y - h, x + w, y + h), rnd.uniform(0, 180), 'center').intersection(lim)
        if p.geom_type == 'Polygon' and p.area > .8:
            s.add(p, z + rnd.random() * 2.5, rnd.choice(mats), .35)


def hopper(s, x0, y0, x1, y1, seed):
    """Open bin full of scrap."""
    s.add(rect(x0, y0, x1, y1, 1), 14.4, 'steel', .9)
    s.add(rect(x0 + 1.6, y0 + 1.6, x1 - 1.6, y1 - 1.6, .6), 6, 'pit', .3)
    junk(s, int((x1 - x0) * (y1 - y0) / 8), x0 + 2, y0 + 2, x1 - 2, y1 - 2, 8.6, seed, 1, 2.8)


def drum(s, x, y0, y1):
    """Toothed intake drum with a striped frame."""
    s.add(rect(x, y0 - 1.5, x + 4.6, y1 + 1.5, 1), 10, 'hazard', .9)
    s.add(rect(x + 4.2, y0, x + 11, y1, .8), 8.6, 'dark', 2.6)
    for i in range(int((y1 - y0) / 3.9)):
        for j in range(2):
            y = y0 + 1.2 + i * 3.9 + j * 1.7
            s.add(rect(x + 5.4 + j * 2.9, y, x + 7 + j * 2.9, y + 1.6), 10, 'steel', .4)


# ---------------------------------------------------------------- buildings


def slab(s, points, z=4, seams=()):
    """Cast ground pad. Everything that can't move sits on one."""
    s.add(poly(points), z, 'concrete', 1.4)
    for line in seams:
        s.line(line)


def plates(s, cx, cy, r, n, size, z, mats, start=0):
    """Ring of bolted plates round a centre. Pass one 'rust' among the 'team' for the repair."""
    w, h = size
    for i in range(n):
        s.add(turn(rect(cx + r - w / 2, cy - h / 2, cx + r + w / 2, cy + h / 2, .5), start + i * 360 / n, (cx, cy)), z, mats[i % len(mats)], .8)


def chimney(s, x, y, r, z=40, hot=True):
    s.add(circ(x, y, r + 2), 16, 'dark', .8)
    s.add(circ(x, y, r), z, 'steel', 1.8)
    s.add(circ(x, y, r * .72), z - 14, 'pit', .5)
    if hot:
        s.lamp(circ(x, y, r * .48), z - 13, 'heat')


def arm(s, x, y, length, angle, z=26, tip='white', width=4.4):
    """Jointed work arm: striped, with a torch or beacon on the end."""
    s.add(circ(x, y, width * 1.15), z - 3, 'dark', .9)
    s.add(turn(rect(x - 3, y - width / 2, x + length, y + width / 2, .5), angle, (x, y)), z, 'hazard', 1)
    a = math.radians(angle)
    ex, ey = x + length * math.cos(a), y + length * math.sin(a)
    s.add(circ(ex, ey, width * .75), z + 1, 'dark', .8)
    if tip:
        s.lamp(circ(ex, ey, width * .42), z + 2, tip)


def arrow(s, x, y, size, z):
    """Painted floor arrow pointing to +X."""
    q = size
    s.add(poly([(x, y - q), (x + q * .55, y - q), (x + q * 1.5, y), (x + q * .55, y + q), (x, y + q), (x + q * .95, y)]), z, 'bone', .1, decal=True)


def barrels(s, x, y, cols, rows, r, z, mats=('rust', 'steel', 'tarp')):
    for i in range(cols):
        for j in range(rows):
            s.add(circ(x + i * r * 2.1, y + j * r * 2.1, r), z, mats[(i * 2 + j) % len(mats)], r * .4)


def bin_round(s, x, y, r, seed, mat='steel', fill=.9):
    """Open round bin with scrap inside."""
    s.add(circ(x, y, r + 1.6), 14, 'dark', 1)
    s.add(circ(x, y, r), 26, mat, 1.8)
    s.add(circ(x, y, r * .82), 16, 'pit', .5)
    rnd = random.Random(seed)
    for _ in range(int(r * r * .55 * fill)):
        d, a = r * .66 * rnd.random() ** .5 * fill, rnd.random() * math.tau
        px, py, w, h = x + d * math.cos(a), y + d * math.sin(a), rnd.uniform(1.2, 3.4), rnd.uniform(.8, 1.8)
        s.add(turn(rect(px - w, py - h, px + w, py + h), rnd.uniform(0, 180), 'center'), 18 + rnd.random() * 4,
              rnd.choice(['scrap', 'scrap', 'scrap2', 'steel', 'rust']), .4)
    for _ in range(2):
        d, a = r * .4 * rnd.random(), rnd.random() * math.tau
        s.lamp(circ(x + d * math.cos(a), y + d * math.sin(a), 1.2), 23, 'amber')
