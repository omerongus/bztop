"""The Brood: aliens born of bio-metal (the scrap itself). In the game as the enemy of the first campaign (a first version).

Read at game size first: the pale cranium is the biggest and brightest shape (about 40% of the body),
outlined in black so it separates from the body; the outline is skull and spine, not legs. Limbs are
few, folded tight to the flanks, banded, with flat ridged joints (never balls). The body is silver chitin
and bone over black recesses; flesh shows only as slivers. One lit weak point on the back.

Biomechanical horror, not vehicles and not insects. The faction's signature is the cranium: a long glossy
banana-shaped dome with a row of ivory teeth and no eyes, about a third of the body. Behind it: bone ribs
over wet maroon flesh, a beaded spine, ribbed steel hoses fused into the flesh from the skull down the
back, vertebral tails ending in a bone blade, thin limbs with bulbous knuckles and one curved hook.
Team colour is living hide: plates of it down the back, and thin lines of it that run on over the bare
skull (the owner's choice over a full crest). Lit team colour stays small: the weak point,
slits and tubes. Bodies are bent and the gait is mid-stride, never symmetric.
"""
import math
import random

from shapely import affinity
from shapely.geometry import LineString
from shapely.ops import transform, unary_union

from .geometry import Sprite, blob, circ, poly, turn
from .knobs import knob


# ---------------------------------------------------------------- anatomy kit


def tube(s, pts, w0, w1, z, mat='chitin', bevel=None, lamp=False):
    """Smooth limb, neck or tail: circles along a path, tapering from half-width w0 to w1."""
    n = len(pts)
    parts = []
    for i in range(n - 1):
        ra = w0 + (w1 - w0) * i / (n - 1)
        rb = w0 + (w1 - w0) * (i + 1) / (n - 1)
        parts.append(unary_union([circ(*pts[i], ra), circ(*pts[i + 1], rb)]).convex_hull)
    s.add(unary_union(parts), z, mat, bevel if bevel is not None else max(w0, w1) * .9, lamp=lamp)


def oval(x, y, rx, ry, ang=0.0):
    return affinity.translate(affinity.rotate(affinity.scale(circ(0, 0, 1), rx, ry), ang), x, y)


def _along(line, t):
    """Point and direction (degrees) at fraction t of a line."""
    L = line.length
    p = line.interpolate(t * L)
    a, b = line.interpolate(max(0, t * L - .6)), line.interpolate(min(L, t * L + .6))
    return p.x, p.y, math.degrees(math.atan2(b.y - a.y, b.x - a.x))


def vertebrae(s, pts, w0, w1, z, n=None, mat='chitin', core='flesh', knob='cranium'):
    """Segmented tail or neck: a flesh core under a chain of glossy beads, each with a bone knob on top."""
    line = LineString(pts)
    n = n or max(4, int(line.length / (w0 + w1) * 1.3))
    tube(s, pts, w0 * .55, w1 * .55, z - 1.4, core)
    for i in range(n):
        t = (i + .5) / n
        x, y, a = _along(line, t)
        w = w0 + (w1 - w0) * t
        s.add(oval(x, y, line.length / n * .44, w, a), z, mat, w * .9)
        if knob:
            s.add(circ(x, y, max(.55, w * .32)), z + .5, knob, .3)


def blade(s, x, y, length, ang, w, z):
    """Bone leaf at the end of a tail."""
    a = math.radians(ang)
    ca, sa = math.cos(a), math.sin(a)
    s.add(poly([(x - sa * w, y + ca * w), (x + ca * length * .45 - sa * w * 1.2, y + sa * length * .45 + ca * w * 1.2),
                (x + ca * length, y + sa * length), (x + ca * length * .45 + sa * w * .6, y + sa * length * .45 - ca * w * .6),
                (x + sa * w, y - ca * w)]), z, 'cranium', w * .5)


def hook(s, x, y, ang, length, w, z):
    """One curved bone hook."""
    pts = [(x, y)]
    for i in range(3):
        a = math.radians(ang - i * 28)
        x, y = x + math.cos(a) * length / 3, y + math.sin(a) * length / 3
        pts.append((x, y))
    tube(s, pts, w, w * .2, z, 'cranium', .3)


def limb(s, pts, w, z, mat='chitin', hook_len=None, bend=1):
    """Thin limb with a bulbous knuckle at every joint and one curved bone hook at the end."""
    tube(s, pts, w, w * .6, z, mat, w * .8)
    for x, y in pts[1:-1]:
        s.add(circ(x, y, w * 1.9), z + .4, mat, w * 1.6)
    (ax, ay), (bx, by) = pts[-2], pts[-1]
    a = math.degrees(math.atan2(by - ay, bx - ax))
    if hook_len != 0:
        hook(s, bx, by, a + 25 * bend, hook_len or w * 5, w * .8, z + .2)


def hoses(s, pts, z, n=2, gap=1.3, w=.75):
    """Ribbed steel hoses fused into the flesh, side by side along a path."""
    line = LineString(pts)
    for k in range(n):
        off = (k - (n - 1) / 2) * gap
        seg = line if not off else line.offset_curve(off)
        if seg.geom_type != 'LineString' or seg.length < 1:
            continue
        coords = list(seg.coords)
        tube(s, coords, w, w, z, 'dark', .5)
        for i in range(int(seg.length / 1.6)):
            x, y, a = _along(seg, (i + .5) * 1.6 / seg.length)
            s.add(oval(x, y, .35, w * 1.15, a), z + .3, 'steel', .2)


def skull(s, x, y, length, width, z, ang=0.0, mouth_glow=True):
    """The cranium: a short jaw with a row of ivory teeth at (x, y), widest just behind, then a long glossy
    dome swept far back, ribbed at its end, with a pale specular streak."""
    a = math.radians(ang)
    ca, sa = math.cos(a), math.sin(a)

    def at(u, v):
        return x + ca * u - sa * v, y + sa * u + ca * v
    half = [(0, 0), (-length * .08, width * .55), (-length * .24, width), (-length * .52, width * .84),
            (-length * .8, width * .46), (-length, width * .14), (-length * 1.04, 0)]
    dome = poly([at(u, v) for u, v in half + [(u, -v) for u, v in reversed(half[1:-1])]])
    s.add(poly([at(1.8, 0), at(-length * .06, width * .7), at(-length * .2, width * .5), at(-length * .2, -width * .5),
                at(-length * .06, -width * .7)]), z - 2, 'pit', .2)
    if mouth_glow:
        s.lamp(poly([at(.6, 0), at(-length * .1, width * .3), at(-length * .1, -width * .3)]), z - 1.6, 'tcoil')
    for v in (-.5, -.25, 0, .25, .5):
        s.add(poly([at(-length * .03, width * v - .45), at(1.4 - abs(v) * 1.6, width * v * .8), at(-length * .03, width * v + .45)]),
              z - .8, 'cranium', .2)
    s.add(dome, z, 'chitin', width * 1.2)
    s.add(poly([at(-length * .2, -width * .35), at(-length * .62, -width * .42), at(-length * .7, -width * .3),
                at(-length * .26, -width * .22)]), z + .6, 'cranium', .3)
    for u in (.74, .83, .91):
        s.add(poly([at(-length * u, -width * .4), at(-length * (u + .04), 0), at(-length * u, width * .4),
                    at(-length * (u + .025), 0)]), z + .4, 'chitin', .4)


def ribcage(s, x0, x1, n, half, z, sweep=.35):
    """Bone ribs swept back over wet flesh; team-coloured ichor shows only in thin slits between them."""
    for i in range(n - 1):
        xm = x0 + (x1 - x0) * (i + .5) / (n - 1)
        for k in (1, -1):
            tube(s, [(xm, k * 1.6), (xm - half * sweep * .4, k * half * .5), (xm - half * sweep, k * half * .8)],
                 .38, .25, z - .8, 'tcoil', .2, lamp=True)
    for i in range(n):
        x = x0 + (x1 - x0) * i / (n - 1)
        for k in (1, -1):
            tube(s, [(x, k * .6), (x - half * sweep * .4, k * half * .58), (x - half * sweep, k * half)], .8, .4, z, 'cranium', .5)
    vertebrae(s, [(x0 + 2, 0), (x1 - 2, 0)], 1.3, 1.1, z + .6, n + 1)


def dorsal_tube(s, x, y, length, ang, w, z):
    """Biomechanical pipe grown out of the back, flared and open at the end, ichor glowing inside."""
    a = math.radians(ang)
    ex, ey = x + math.cos(a) * length, y + math.sin(a) * length
    vertebrae(s, [(x, y), ((x + ex) / 2, (y + ey) / 2), (ex, ey)], w, w * .85, z, max(3, int(length / w / 1.6)), knob=None)
    s.add(circ(ex, ey, w * 1.35), z + 1.2, 'chitin', w * .5)
    s.add(circ(ex, ey, w * .8), z + .8, 'pit', .2)
    s.lamp(circ(ex, ey, w * .5), z + 1.0, 'tlight')


def throat(s, x, y, r, z):
    """Glowing sac in the throat: lights the ground (team colour)."""
    s.fans.append((x, y, r * 2.4))
    s.add(circ(x, y, r * 1.2), z, 'flesh', r * .5)
    s.lamp(circ(x, y, r * .75), z + .4, 'tcoil')


def blisters(s, pts, z):
    """Swollen blisters on the flesh, each with a wet glint."""
    for x, y, r in pts:
        s.add(circ(x, y, r), z, 'flesh', r)
        s.add(circ(x - r * .35, y - r * .35, r * .3), z + .4, 'cranium', .2)


def bend(s, c, x0=0.0):
    """Bend the whole drawing sideways along its length (y += c * (x - x0)^2): a body mid-stride."""
    def f(x, y, z=None):
        return x, y + c * (x - x0) ** 2

    for p in s.parts:
        p['shape'] = transform(f, p['shape'])
    s.lines = [(i, transform(f, ln)) for i, ln in s.lines]
    s.fans = [(x, y + c * (x - x0) ** 2, r) for x, y, r in s.fans]
    return s


def turned(p, about, deg):
    """Point p turned deg degrees around another."""
    a, dx, dy = math.radians(deg), p[0] - about[0], p[1] - about[1]
    return about[0] + dx * math.cos(a) - dy * math.sin(a), about[1] + dx * math.sin(a) + dy * math.cos(a)


def outlined(s, shape, z, mat, bevel, pad=.7):
    """A shape with a black rim drawn under it, so it separates from what is behind."""
    s.add(shape.buffer(pad), z - .3, 'pit', .2)
    s.add(shape, z, mat, bevel)


def torn_edge(at, x, half, depth, n=5):
    """Points across a hide edge, right to left, with n teeth reaching forward. at(u, v) places them."""
    pts = []
    for i in range(n):
        v = half * (1 - 2 * (i + .5) / n)
        reach = depth * (1.0, .55, 1.2, .7, .9)[i % 5]
        pts += [at(x, v + half / n), at(x + reach, v)]
    return pts + [at(x, -half)]


def back_plates(s, xs, half, z, sweep=3.0):
    """Overlapping plates of glowing team hide down the back, front one on top. half: half width of each plate."""
    for x, w in reversed(list(zip(xs, half))):
        edge = torn_edge(lambda u, v: (u, v), x, w, 2.2, 3)
        outlined(s, poly(edge + [(x - sweep, -w * 1.02), (x - sweep * 2.2, -w * .5), (x - sweep * 2.6, 0),
                                 (x - sweep * 2.2, w * .5), (x - sweep, w * 1.02)]), z, 'glowhide', 1.8, .5)


WIDE_SKULL = 7      # half-width from which a skull carries two lines of hide; on a narrower one they run together


def cranium(s, x, y, length, width, z, ang=0.0, jaw=0.0, curve=.06):
    """The faction's signature: a long bone-grey skull, about 3:1, swept back to a flared crest, with a
    dark ridge down the middle, two black socket pits, a jaw line and ivory teeth at the front. jaw > 0
    opens two mandibles that far apart (the Gorger's mouth). curve bends it like a banana. One thin line of
    team hide (two on a wide skull) runs along it from the neck, tapering out before the eyes."""
    a = math.radians(ang)
    ca, sa = math.cos(a), math.sin(a)

    def at(u, v):
        v = v + curve * u * u / max(length, 1)
        return x + ca * u - sa * v, y + sa * u + ca * v
    L, W = length, width
    half = [(0, 0), (-L * .05, W * .4), (-L * .15, W * .74), (-L * .36, W * .84), (-L * .6, W * .88), (-L * .8, W),
            (-L * .92, W * .86), (-L * 1.0, W * .4), (-L * 1.04, 0)]
    dome = poly([at(u, v) for u, v in half + [(u, -v) for u, v in reversed(half[1:-1])]])
    if jaw:
        for k in (1, -1):
            m = poly([at(-L * .1, k * W * .3), at(L * .25, k * (W * .5 + jaw)), at(L * .45, k * (jaw * .6)),
                      at(L * .2, k * jaw * .7), at(-L * .05, k * W * .1)])
            outlined(s, m, z - 1, 'cranium', .8, .5)
    s.add(poly([at(2.4, 0), at(-L * .05, W * .8), at(-L * .2, W * .6), at(-L * .2, -W * .6), at(-L * .05, -W * .8)]), z - 2, 'pit', .2)
    s.lamp(poly([at(1, 0), at(-L * .12, W * .35), at(-L * .12, -W * .35)]), z - 1.6, 'tcoil')
    for v in (-.6, -.3, 0, .3, .6):
        s.add(poly([at(-L * .02, W * v - .55), at(2.2 - abs(v) * 1.6, W * v * .85), at(-L * .02, W * v + .55)]), z - .8, 'cranium', .2)
    outlined(s, dome, z, 'cranium', W * .8)
    s.add(poly([at(-L * .06, -W * .5), at(-L * .08, 0), at(-L * .06, W * .5), at(-L * .1, 0)]), z + .3, 'pit', .1)
    for k in (1, -1):
        s.add(oval(*at(-L * .15, k * W * .44), L * .08, W * .32, ang + 20 * k), z + .4, 'pit', .2)
    # At least 4 game px wide at the back, or they vanish in the game.
    lines, w = ((0,), max(W * .27, 2)) if W < WIDE_SKULL else ((-.5, .5), max(W * .2, 1.7))
    for v in lines:
        line = poly([at(-L * .24, W * v * .75), at(-L * .45, W * v + w * .8), at(-L * .8, W * v + w), at(-L * 1.0, W * v * .8 + w),
                     at(-L * 1.12, W * v * .6), at(-L * 1.0, W * v * .8 - w), at(-L * .8, W * v - w), at(-L * .45, W * v - w * .8)])
        outlined(s, line, z + .6, 'hide', 1.2, .4)
    s.add(poly([at(-L * .22, -W * .28), at(-L * .72, -W * .36), at(-L * .76, -W * .26), at(-L * .26, -W * .18)]), z + .5, 'cranium', .2)
    for k in (1, -1):
        for i in range(5):
            u = .4 + i * .1
            s.add(poly([at(-L * u, k * W * .6), at(-L * (u + .03), k * W * .95), at(-L * (u + .05), k * W * .9),
                        at(-L * (u + .02), k * W * .58)]), z + .3, 'chitin', .2)


def banded(s, pts, w0, w1, z, spur=False):
    """Folded limb: tapering chitin shaft with dark bands, flat ridges at the joints, an elbow spur and
    one hook."""
    tube(s, pts, w0, w1, z, 'chitin', max(w0, w1) * .7)
    line = LineString(pts)
    for i in range(int(line.length / 1.7)):
        x, y, a = _along(line, (i + .5) * 1.7 / line.length)
        w = w0 + (w1 - w0) * (i + .5) * 1.7 / line.length
        s.add(oval(x, y, .3, w * 1.05, a), z + .2, 'pit', .1)
    for j, (x, y) in enumerate(pts[1:-1]):
        (px, py), (nx, ny) = pts[j], pts[j + 2]
        a = math.atan2(ny - py, nx - px)
        s.add(oval(x, y, .6, w0 * 1.4, math.degrees(a)), z + .5, 'cranium', .3)
        if spur:
            out = math.atan2(y - (py + ny) / 2, x - (px + nx) / 2)
            s.add(poly([(x + math.cos(out + 1.4) * w0 * .7, y + math.sin(out + 1.4) * w0 * .7),
                        (x + math.cos(out) * w0 * 3, y + math.sin(out) * w0 * 3),
                        (x + math.cos(out - 1.4) * w0 * .7, y + math.sin(out - 1.4) * w0 * .7)]), z + .3, 'cranium', .2)
    (ax, ay), (bx, by) = pts[-2], pts[-1]
    hook(s, bx, by, math.degrees(math.atan2(by - ay, bx - ax)) + 20, w1 * 6, w1 * .9, z + .3)


def carapace(s, pts_half, z, plates=(), slits=True):
    """Silver chitin body from a half outline (front to back, y >= 0), with transverse bone plates and
    flesh slivers glowing ichor between them."""
    body = poly(pts_half + [(x, -y) for x, y in reversed(pts_half) if y != 0])
    outlined(s, body, z, 'chitin', 2.2)
    for k, (x, w) in enumerate(plates):
        if slits and k:
            xm = (x + plates[k - 1][0]) / 2
            s.add(oval(xm, 0, .7, w * .9), z + .3, 'flesh', .3)
            s.lamp(oval(xm, 0, .3, w * .55), z + .5, 'tcoil')
        s.add(poly([(x + 1.2, 0), (x + .6, w * .55), (x - .8, w), (x - 1.6, w * .9), (x - .6, w * .5), (x - .2, 0),
                    (x - .6, -w * .5), (x - 1.6, -w * .9), (x - .8, -w), (x + .6, -w * .55)]), z + .8, 'cranium', .5)


## Lit-side outline of moving Brood: a wet bone-green sheen that lifts them off dark ground.
WET_RIM = (159, 196, 138, .7)


def weak_point(s, x, y, r, z, feeds=(), ground=False):
    """One swollen team-coloured sac on the back, ringed in black, fed by hoses: where to shoot.
    ground: also light the ground in team colour (buildings only; under a creature it reads as blood)."""
    for pts in feeds:
        hoses(s, pts, z - .6, 1, 1, .8)
    if ground:
        s.fans.append((x, y, r * 1.2))
    s.add(circ(x, y, r + 1), z - .3, 'pit', .2)
    s.lamp(circ(x, y, r), z, 'tcoil')
    s.add(oval(x, y, r * .15, r * .95, 30), z + .2, 'pit', .1)
    s.lamp(circ(x - r * .3, y - r * .3, r * .45), z + .4, 'tlight')


def spine(s, pts, w, z, n=6):
    """A chain of separate vertebra knuckles with black gaps between them, skull to tail."""
    line = LineString(pts)
    for i in range(n):
        x, y, a = _along(line, (i + .5) / n)
        s.add(oval(x, y, line.length / n * .5, w * 1.05, a), z - .2, 'pit', .1)
        s.add(oval(x, y, line.length / n * .32, w, a), z, 'cranium', w * .7)


def flank_ribs(s, xs, half, z, k_sides=(1, -1)):
    """Bone-grey rib arcs curling round the flanks."""
    for x in xs:
        for k in k_sides:
            tube(s, [(x, k * half * .35), (x - 1.5, k * half * .8), (x - 3.8, k * half * 1.02)], .75, .4, z, 'cranium', .4)


def drips(s, pts, z):
    """Wet glints: ichor beads on the chitin."""
    for x, y, r in pts:
        s.add(circ(x, y, r), z, 'flesh', r * .8)
        s.add(circ(x - r * .3, y - r * .3, r * .35), z + .3, 'cranium', .1)


# ---------------------------------------------------------------- units


def skitter_hull():
    """Scout. A hand that runs: a flat palm with bone knuckles, five long jointed fingers curled forward
    to grip, a vertebral wrist that becomes a whip tail. From above you can tell it is fast because it is
    all reach and trailing tail."""
    s = Sprite(22)
    s.rim = WET_RIM
    vertebrae(s, [(-7, 0), (-15, 3.5), (-23, 0), (-30, -4.5), (-37, -2), (-41, 2)], 2.4, .9, 6.5)
    hook(s, -41, 2, 150, 5, 1, 7)
    splay = 28      # degrees outward, less for the inner fingers
    for (x0, y0), mid, knuckle, end in (((5, 6.4), (10, 13), (15, 17), (20, 15)), ((7, 2.6), (14, 6), (21, 7), (25, 4)),
                                        ((7, -1.6), (14, -4.4), (21, -5.4), (25, -2.4)), ((5, -5.8), (10, -12.4), (15, -16.4), (20, -14.4)),
                                        ((-2, 8), (-4, 14), (1, 17), (5, 15))):
        turn = splay * (.45 if abs(y0) < 3 else 1) * (1 if y0 > 0 else -1)
        banded(s, [(x0, y0), *(turned(p, (x0, y0), turn) for p in (mid, knuckle, end))], 1.9, 1, 6)
    palm = poly([(7, -7.4), (8.4, 0), (7, 7.4), (-2, 8.8), (-8, 6), (-10, 0), (-8, -6), (-2, -8.8)])
    outlined(s, palm, 8, 'cranium', 2.4)
    cover = poly(torn_edge(lambda u, v: (u, v), knob('skitter/crest', 1.5, -4, 6), 8.4, 3)
                 + [(-3, -9.4), (-8.6, -6.6), (-13, -1.8), (-13, 1.8), (-8.6, 6.6), (-3, 9.4)])
    outlined(s, cover, 9, 'glowhide', 2.4, .5)
    for x, y in ((6, 6), (7.4, 2.4), (7.4, -1.8), (6, -5.6), (-1, 7.6)):
        s.add(circ(x, y, 1.6), 9.2, 'cranium', 1)
    flank_ribs(s, (2, -2), knob('skitter/rib reach', 7.4, 3, 12), 9.2)
    spine(s, [(5, 0), (-9, 0)], 1.3, 9.6, 4)
    weak_point(s, -3, -2.6, knob('skitter/team sac', 3.8, 2, 7), 10, feeds=([(5, -4), (0, -4)],))
    drips(s, ((2, 5, .8), (-7, 4, .6)), 9.6)
    return bend(s, .004)


def stalker_hull():
    """Light. Long and low: one oversized mantis claw on the right and a withered stub on the left, two
    thick backward-kneed legs a side, a vertebral tail raised and curled over to one side. The skull
    is the turret."""
    s = Sprite(26)
    s.rim = WET_RIM
    banded(s, [(-5, 5), (-13, 10), (-21, 7)], 2.2, 1.1, 6)
    banded(s, [(-12, 4), (-19, 12), (-27, 12)], 2, 1, 6)
    banded(s, [(-6, -5), (-12, -11), (-21, -10)], 2.2, 1.1, 6)
    banded(s, [(-12, -4), (-18, -9), (-26, -6)], 2, 1, 6)
    carapace(s, [(9, 3), (5, 6.4), (-4, 7), (-11, 5), (-15, 1.8), (-15, 0)], 9, ((6, 5), (1, 6.2), (-4, 6.4), (-9, 5)))
    banded(s, [(4, 6), (8, 14), (20, 17), (31, 10)], 2.6, 1.6, 10)
    s.add(poly([(30, 12.6), (38, 9), (41, 2), (35, 6), (30, 8)]).buffer(.4), 10.4, 'cranium', .8)
    banded(s, [(4, -6), (7, -10), (11, -10)], 1.6, 1.2, 9, spur=False)
    flank_ribs(s, (5, 0, -5, -10), knob('stalker/rib reach', 6.4, 3, 11), 10.6)
    back_plates(s, (4, -2, -8, -13), (6.4, 7, 6, 4), 11)
    spine(s, [(9, 0), (-13, 0)], 1.4, 11.6, 6)
    drips(s, ((-3, 4.4, .8), (-12, -3.6, .6), (2, -5.6, .7)), 11)
    vertebrae(s, [(-13, 0), (-21, -3), (-26, -9), (-24, -16), (-15, -19), (-6, -16)], 3.4, 1.2, 12)
    blade(s, -6, -16, 9, 25, 2, 12.6)
    weak_point(s, -8, 2.4, knob('stalker/team sac', 4.4, 2, 8), 12.4, feeds=([(8, 2), (0, 5), (-5, 4)], [(8, -2), (-1, -5), (-6, 1)]))
    return bend(s, .003)


def stalker_top():
    """The skull on a short neck, 40% of the body: the jaws are the weapon."""
    s = Sprite(26)
    s.rim = WET_RIM
    s.pivot_z = 12
    vertebrae(s, [(-2, 0), (5, 0)], 2.6, 2.4, 14, 3)
    cranium(s, 29, 0, knob('stalker/skull length', 27, 14, 40), knob('stalker/skull width', 4.8, 3, 9), 17, curve=.08)
    return s


BRUTE_WIDTH = .8    # of the Brute's body and hump as first drawn; its limbs keep their size and move in


def narrowed(s, first, width):
    """Squeeze the parts drawn since part number `first` sideways."""
    for p in s.parts[first:]:
        p['shape'] = affinity.scale(p['shape'], 1, width, origin=(0, 0))
    s.lines = [(i, affinity.scale(ln, 1, width, origin=(0, 0)) if i >= first else ln) for i, ln in s.lines]


def brute_hull():
    """Heavy. Head forward, hump behind: a huge skull low at the front between two scythes (the right
    one bigger), a lumped shoulder, a black wet hump of blisters and dorsal tubes, three thick legs a
    side and a heavy tail."""
    s = Sprite(36)
    s.rim = WET_RIM
    width = BRUTE_WIDTH
    vertebrae(s, [(-22, 0), (-30, 5), (-38, 2), (-45, 7), (-50, 3)], 5, 1.8, 7)
    blade(s, -49.5, 3, -9, 170, 2.4, 7.6)
    for pts in (((-4, 13), (-12, 21), (-22, 19)), ((-15, 12), (-24, 19), (-32, 15)),
                ((-5, -13), (-13, -19), (-23, -17)), ((-16, -11), (-25, -15), (-32, -11))):
        inward = math.copysign(13 * (1 - width), pts[0][1])
        banded(s, [(x, y - inward) for x, y in pts], 3, 1.5, 6)
    trunk = len(s.parts)
    body = poly([(14, 9), (8, 16), (-6, 19), (-18, 15), (-24, 7), (-25, 0), (-24, -7), (-18, -15), (-6, -19), (8, -16), (14, -9)])
    outlined(s, body, 9, 'chitin', 3)
    s.add(oval(-6, 0, 14, 9, -4), 11, 'chitin', 5)
    back_plates(s, (8, 0, -8, -16), (15, 17, 16, 12), 10.4, 3.4)
    flank_ribs(s, (10, 4, -2, -8, -14), knob('brute/rib reach', 17, 9, 24), 10.6)
    blisters(s, ((-19, 9, 2.8), (-21, 4.4, 1.8), (-17, 13, 1.8), (-19, -10, 2.2), (4, 15, 2.6), (8, 13, 1.6)), 11.4)
    drips(s, ((-6, -12, .9), (-12, 8, .8), (0, -6, .7)), 12)
    hoses(s, [(13, -5), (2, -9), (-12, -9), (-20, -4)], 12, 3, 1.5, .75)
    hoses(s, [(13, 4), (2, 5), (-8, 3)], 12.6, 2, 1.5, .75)
    spine(s, [(14, 0), (-22, 0)], 2, 14.6, 7)
    narrowed(s, trunk, width)
    weak_point(s, -17, -6 * width, knob('brute/team sac', 5, 2, 10), 15.4, feeds=([(10, -9 * width), (-4, -12 * width), (-13, -10 * width)],))
    for y, a, L in ((-6, -150, 11), (-11, -125, 9), (8, 150, 10)):
        dorsal_tube(s, -12, y * width, L, a, 1.8, 14)
    spread = 12     # degrees the scythes open away from the skull
    for k, big in ((1, knob('brute/right scythe', 1.25, 0.6, 1.8)), (-1, knob('brute/left scythe', 0.9, 0.6, 1.8))):
        banded(s, [(10, 12 * k * width), (16, 20 * k), (25 * big, 22 * k)], 3.2, 2.4, 10, spur=False)
        sc = poly([(24, 24 * k), (33, 23 * k), (44, 16 * k), (50, 7 * k), (41, 12 * k), (31, 17 * k), (24, 19 * k)])
        sc = affinity.rotate(affinity.scale(sc, big, big, origin=(24, 21 * k)), k * spread, origin=(24, 21 * k))
        outlined(s, sc, 11, 'cranium', 1.2)
    cranium(s, 42, 0, knob('brute/skull length', 30, 15, 45), knob('brute/skull width', 8.4, 4, 15), 13, curve=-.05)
    return bend(s, -.003)


def brute_top():
    """The weapon is an organ on the hump, behind the head: a lumpy wet mound with a puckered orifice,
    three hoses plugged into it from behind, spines poking out of the hole."""
    s = Sprite(36)
    s.rim = WET_RIM
    s.pivot_z = 15
    for y in (-3, 0, 3):
        hoses(s, [(-20, y * 1.8), (-14, y * 1.2), (-9, y * .6)], 18.6, 1, 1, .8)
    mound = poly([(0, 0), (-2, 5), (-7, 7.4), (-13, 6), (-15, 1), (-13, -5), (-8, -7.6), (-3, -5.4)])
    trunk = len(s.parts)
    outlined(s, mound, 20, 'chitin', 4)
    blisters(s, ((-11, 4.4, 1.6), (-12, -3.6, 1.2)), 21)
    narrowed(s, trunk, BRUTE_WIDTH)
    for i in range(7):
        a = math.tau * i / 7
        s.add(poly([(-4 + math.cos(a) * 1.4, math.sin(a) * 1.4), (-4 + math.cos(a + .35) * 4.2, math.sin(a + .35) * 4.2),
                    (-4 + math.cos(a - .35) * 4.2, math.sin(a - .35) * 4.2)]), 21.4, 'flesh', .5)
    s.add(circ(-3.6, 0, 1.8), 20.4, 'pit', .3)
    s.lamp(circ(-3.6, 0, 1.2), 20.6, 'tlight')
    for a in (5, 35, -30):
        r = math.radians(a)
        s.add(poly([(-4 + math.cos(r) * 1.4 - math.sin(r) * .5, math.sin(r) * 1.4 + math.cos(r) * .5), (-4 + math.cos(r) * 7.4, math.sin(r) * 7.4),
                    (-4 + math.cos(r) * 1.4 + math.sin(r) * .5, math.sin(r) * 1.4 - math.cos(r) * .5)]), 22, 'cranium', .3)
    return s


def gorger_hull():
    """Harvester. A gut that walks: a pear-shaped sac of glowing bio-metal caged by ivory rib bars, hoses
    plugged into it, dragged on short thick legs; in front a long skull whose jaws hang wide open."""
    s = Sprite(30)
    s.rim = WET_RIM
    vertebrae(s, [(-26, 0), (-33, -4), (-38, 0)], 3, 1.2, 6)
    for x, k in ((4, 1), (-6, 1.1), (-15, .9)):
        banded(s, [(x, 8), (x - 5, 14 * k), (x - 11, 13 * k)], 2.2, 1.1, 6)
        banded(s, [(x, -8), (x - 4, -13 / k), (x - 10, -14 / k)], 2.2, 1.1, 6)
    sac = poly([(4, 0), (2, 8), (-6, 13), (-16, 14), (-25, 9), (-28, 1), (-26, -8), (-17, -12), (-6, -11), (2, -7)])
    outlined(s, sac, 9, 'flesh', 5)
    s.add(sac.buffer(-2.2), 11, 'scrap', 5)
    s.add(oval(-14, 2.6, 8, 6, 10), 13, 'scrap2', 3.4)
    for x, y, r in ((-9, -2, 1.5), (-16, 5.4, 1.4), (-12, 8, 1.0), (-5, 5, 1.1), (-20, 0, 1.1)):
        s.lamp(circ(x, y, r), 13.6, 'core')
    for x in (-2, -8, -14, -20, -25):
        w = (11, 13, 13, 11, 7)[(-x) // 6 if x > -24 else 4]
        tube(s, [(x + 1, -w), (x - 1, -w * .4), (x - 1.4, 0), (x - 1, w * .4), (x + 1, w)], .9, .9, 14.6, 'cranium', .5)
    hoses(s, [(10, 3), (2, 6), (-6, 10)], 13.6, 2, 1.4, .75)
    hoses(s, [(10, -3), (1, -6), (-7, -9)], 13.6, 1, 1.4, .75)
    weak_point(s, -23, -3, knob('gorger/team sac', 3, 1.5, 7), 14.6, feeds=([(-6, -10), (-16, -9), (-21, -6)],))
    back_plates(s, (6, 1), (8, 9), 14, 2.6)
    vertebrae(s, [(4, 0), (10, 0)], 4.4, 4.4, 10, 3)
    cranium(s, 30, 0, knob('gorger/skull length', 22, 12, 34), knob('gorger/skull width', 6, 3, 11), 12, jaw=knob('gorger/jaw', 5, 1, 10))
    return bend(s, .005)


# ---------------------------------------------------------------- buildings


def creep(s, x, y, rx, ry, seed, z=2):
    """The apron of living ground a Brood building grows from: wet violet-black, darker than the
    terrain, with torn tendril edges and veins that run out and fade into the ground."""
    rng = random.Random(seed)
    for i in range(14):
        a = rng.uniform(0, math.tau)
        mid = a + rng.uniform(-.25, .25)
        r1 = rng.uniform(1.1, 1.5)
        tube(s, [(x + math.cos(a) * rx * .5, y + math.sin(a) * ry * .5), (x + math.cos(mid) * rx * .9, y + math.sin(mid) * ry * .9),
                 (x + math.cos(mid + rng.uniform(-.25, .25)) * rx * r1, y + math.sin(mid + rng.uniform(-.25, .25)) * ry * r1)],
             3.2 if i % 3 == 0 else 2, .5, z - .5, 'creep', 1.2)
    s.add(blob(x, y, rx, ry, rng, 44, .34), z, 'creep', 2.4)
    for _ in range(9):
        a, d = rng.uniform(0, math.tau), rng.uniform(.3, .8)
        s.add(blob(x + math.cos(a) * rx * d, y + math.sin(a) * ry * d, rx * .1, ry * .07, rng, 12, .3), z + .6, 'flesh', 1)


def maw(s, x, y, r, ang, z, team=False):
    """A puckered feeding mouth: black hole, flesh lips, teeth pointing in."""
    s.add(oval(x, y, r * 1.25, r, ang), z, 'flesh', r * .7)
    s.add(oval(x, y, r * .75, r * .55, ang), z + .4, 'pit', .3)
    for i in range(7):
        t = math.tau * i / 7
        c, d = math.cos(t), math.sin(t)
        s.add(poly([(x + c * r * 1.05, y + d * r * .85 - .6), (x + c * r * .4, y + d * r * .3), (x + c * r * 1.05, y + d * r * .85 + .6)]), z + .8, 'cranium', .3)
    if team:
        s.lamp(oval(x, y, r * .35, r * .25, ang), z + .5, 'tcoil')


def hive_core():
    """The Brood's heart and their Foundry. A swollen, lopsided mound grown out of living ground: fused
    skulls along one flank, a ribcage arching over the hump, a pale skull-heart in the middle with
    half-digested scrap shards stuck in its flesh, feeding maws where Gorgers unload, uneven team sacs.
    Nothing round, nothing on legs: it is rooted. The biggest thing they have; kill it and they lose."""
    s = Sprite(90)
    rng = random.Random(4)
    creep(s, -4, 2, 96, 78, 7)
    hump = poly([(46, -10), (40, 24), (18, 44), (-14, 48), (-46, 36), (-62, 10), (-58, -22), (-36, -44), (-4, -50), (26, -40)])
    outlined(s, hump, 10, 'chitin', 12)
    s.add(blob(-20, 14, 30, 22, rng, 20, .2), 15, 'chitin', 8)
    s.add(blob(10, -18, 26, 18, rng, 20, .2), 15, 'chitin', 7)
    for i, (x, w) in enumerate(((24, 27), (8, 36), (-8, 39), (-24, 36), (-40, 27))):
        back_plates(s, (x,), (w,), 16 + i * .1, 6)
    for x, y, r, a in ((52, 6, 7, 0), (-30, 50, 6, 100), (-64, -14, 6.4, 190)):
        maw(s, x, y, r * 1.3, a, 12)
    ribs = ((1, 1, 1), (.8, .55, 1), (1.1, 1, .7), (.9, 1, 1.05), (1, .5, .9), (.75, .9, .6))
    for i, (len_r, len_l, kink) in enumerate(ribs):
        x = -46 + i * 14 + (i % 2) * 3
        half = 40 - abs(i - 2.5) * 5
        for k, L in ((1, len_r), (-1, len_l)):
            pts = [(x, k * 3), (x - 5 * kink, k * half * .55 * L), (x - 13 * kink, k * half * .9 * L), (x - 22 * kink, k * half * .98 * L)]
            if L < .6:
                pts = pts[:3]
            tube(s, pts, 3.4 - i * .2, 1.2, 22 + (i % 2), 'cranium', 2.2)
    spine(s, [(34, -2), (-58, 4)], 3.6, 24, 9)
    hoses(s, [(30, 14), (14, 26), (-6, 30), (-28, 26)], 23, 2, 1.6, .8)
    outlined(s, blob(4, -6, 20, 16, rng, 18, .15), 25, 'flesh', 7)
    cranium(s, 30, -8, 34, 12, 30, ang=-8, curve=.02)
    for x, y, a in ((-4, -14, 30), (8, 4, -40), (-8, 2, 80), (14, -18, 10)):
        s.add(poly([(x - 3.4, y - 1.2), (x + 3.6, y - .6), (x + 2.4, y + 1.6), (x - 3, y + 1)]), 26.5, 'scrap', .6)
    cranium(s, 70, -28, 22, 8, 18, ang=-24, curve=.04)
    cranium(s, 56, 32, 18, 6, 16, ang=34, curve=-.06)
    for x, y, r in ((-26, 24, 7), (-16, 32, 5), (-34, 34, 4.4)):
        weak_point(s, x, y, r, 21, ground=True)
    s.glows += [(-24, 30, 40, 'team', .5)]
    drips(s, ((-22, -10, 1.3), (12, 14, 1.1), (-30, 6, 1), (30, -12, 1.2)), 25)
    s.glows += [(0, 0, 110, 'team', .2)]
    s.radius = 135  # half again as large: the boss of the campaign must dwarf a Brute
    return s.enlarge(1.5)


def spawning_pit():
    """Where the Brood are born: a sunken wound in living ground. A pure black hole with no glow, lips
    of chitin torn open on one side, pale teeth pointing in and catching the light, one cluster of eggs
    lit in team colour, and a newborn's big white claw hooked over the torn lip."""
    s = Sprite(54)
    rng = random.Random(9)
    creep(s, 0, 0, 56, 46, 11)
    lip = poly([(30, -8), (24, -22), (6, -31), (-16, -30), (-32, -18), (-36, 0), (-30, 18), (-14, 28), (8, 27), (22, 16), (16, 6), (24, 0)])
    outlined(s, lip, 6, 'chitin', 5)
    # Torn petals of hide folded back over the lip, uneven, leaving the claw's side bare.
    for a, w, reach in ((58, 17, 9), (128, 20, 13), (92, 22, 8), (196, 19, 9), (164, 23, 14), (232, 20, 8), (268, 24, 13), (302, 15, 9)):
        def rim(deg, out):
            c, d = math.cos(math.radians(deg)), math.sin(math.radians(deg))
            return -1 + c * (30 + out), -1 + d * (27 + out)
        petal = poly([rim(a - w, -2), rim(a - w * .8, 4), rim(a - w * .35, reach * .75), rim(a + w * .15, reach), rim(a + w * .4, reach * .5),
                      rim(a + w * .85, 4), rim(a + w, -2), rim(a, -4)])
        outlined(s, petal.buffer(.8), 6.3, 'glowhide', 3.4, .5)
    s.add(lip.buffer(-3.4), 6.4, 'cranium', 1.6)
    hole = poly([(26, -6), (20, -17), (4, -24), (-14, -23), (-26, -13), (-29, 0), (-24, 13), (-10, 21), (6, 20), (14, 11), (10, 4), (22, 0)])
    s.add(hole, 7, 'pit', .2)
    s.add(hole.buffer(-6), 2, 'pit', .2)
    for i in range(16):
        a = math.tau * i / 16
        if -.6 < a - .2 < .6 or a > math.tau - .4:
            continue
        L = 8 if i % 2 else 5
        ex, ey = math.cos(a) * 25, math.sin(a) * 20
        s.add(poly([(ex - math.sin(a) * 1.8 - 2, ey + math.cos(a) * 1.8), (ex * (1 - L / 25) - 2, ey * (1 - L / 22)),
                    (ex + math.sin(a) * 1.8 - 2, ey - math.cos(a) * 1.8)]), 8, 'cranium', .5)
    for (x0, y0), mid, end in (((14, 2), (30, -6), (40, 4)), ((12, 6), (28, 10), (36, 18))):
        banded(s, [(x0, y0), mid, end], 2.8, 1.6, 9)
    s.add(poly([(39, 2), (46, 10), (44, 18), (40, 12)]).buffer(.4), 10, 'cranium', 1)
    s.add(poly([(35, 16), (40, 24), (36, 28), (33, 21)]).buffer(.4), 10, 'cranium', 1)
    for x, y, r in ((-30, -30, 5.6), (-22, -36, 4.6), (-38, -24, 4.2), (-34, -38, 3.6)):
        outlined(s, oval(x, y, r * 1.2, r, rng.uniform(0, 180)), 8, 'flesh', r * .8, .5)
        s.lamp(oval(x + .4, y + .3, r * .6, r * .45, 30), 9, 'tcoil')
    s.fans.append((-30, -32, 14))
    drips(s, ((-6, -27, 1), (18, -16, .9)), 9)
    return s


BROOD = {
    'skitter': ('Skitter (Brood scout)', skitter_hull, None, 32),
    'stalker': ('Stalker (Brood light)', stalker_hull, stalker_top, 32),
    'brute': ('Brute (Brood heavy)', brute_hull, brute_top, 32),
    'gorger': ('Gorger (Brood harvester)', gorger_hull, None, 32),
    'hive_core': ('Hive Core (Brood base)', hive_core, None, 1),
    'spawning_pit': ('Spawning Pit (Brood spawner)', spawning_pit, None, 1),
}
