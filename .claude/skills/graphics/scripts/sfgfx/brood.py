"""The Brood: aliens born of bio-metal (the scrap itself). Drafts for review, not in the game yet.

Biomechanical horror, not vehicles and not insects. The faction's signature is the cranium: a long glossy
banana-shaped dome with a row of ivory teeth and no eyes, about a third of the body. Behind it: bone ribs
over wet maroon flesh, a beaded spine, ribbed steel hoses fused into the flesh from the skull down the
back, vertebral tails ending in a bone blade, thin limbs with bulbous knuckles and one curved hook.
Team colour is a wound, never a shell: thin glowing slits between the ribs, the mouths of the dorsal
tubes and the throat. Bodies are bent and the gait is mid-stride, never symmetric.
"""
import math

from shapely import affinity
from shapely.geometry import LineString
from shapely.ops import transform, unary_union

from .geometry import Sprite, circ, poly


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


def vertebrae(s, pts, w0, w1, z, n=None, mat='chitin', core='flesh', knob='bone'):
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
                (x + sa * w, y - ca * w)]), z, 'bone', w * .5)


def hook(s, x, y, ang, length, w, z):
    """One curved bone hook."""
    pts = [(x, y)]
    for i in range(3):
        a = math.radians(ang - i * 28)
        x, y = x + math.cos(a) * length / 3, y + math.sin(a) * length / 3
        pts.append((x, y))
    tube(s, pts, w, w * .2, z, 'bone', .3)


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
              z - .8, 'bone', .2)
    s.add(dome, z, 'chitin', width * 1.2)
    s.add(poly([at(-length * .2, -width * .35), at(-length * .62, -width * .42), at(-length * .7, -width * .3),
                at(-length * .26, -width * .22)]), z + .6, 'bone', .3)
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
            tube(s, [(x, k * .6), (x - half * sweep * .4, k * half * .58), (x - half * sweep, k * half)], .8, .4, z, 'bone', .5)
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
        s.add(circ(x - r * .35, y - r * .35, r * .3), z + .4, 'bone', .2)


def bend(s, c, x0=0.0):
    """Bend the whole drawing sideways along its length (y += c * (x - x0)^2): a body mid-stride."""
    def f(x, y, z=None):
        return x, y + c * (x - x0) ** 2

    for p in s.parts:
        p['shape'] = transform(f, p['shape'])
    s.lines = [(i, transform(f, ln)) for i, ln in s.lines]
    s.fans = [(x, y + c * (x - x0) ** 2, r) for x, y, r in s.fans]
    return s


# ---------------------------------------------------------------- units


def skitter_hull():
    """Scout. A hand that runs: four long fingers reaching forward to grip, an opposed thumb, a raised
    palm whose wrist is a small cranium sweeping into a long vertebral whip."""
    s = Sprite(20)
    vertebrae(s, [(-8, 0), (-16, 2.5), (-24, 0), (-31, -3), (-37, -1)], 2.2, .9, 6.5)
    blade(s, -36.5, -1, -7, 172, 1.5, 7)
    for pts in (((6, 3), (14, 8), (22, 10), (27, 7)), ((7, 1), (16, 3), (25, 3), (30, 0)),
                ((7, -1.4), (15, -4), (23, -5), (28, -2.6)), ((5, -3.4), (11, -9), (18, -12), (22, -10)),
                ((-1, 4.6), (-2, 11), (4, 16), (10, 17))):
        limb(s, pts, .8, 5.5, hook_len=3.6, bend=-1 if pts[1][1] > 0 else 1)
    s.add(oval(1, 0, 8, 5.8, 4), 8, 'flesh', 3)
    for x in (5.5, 2.5, -.5):
        s.add(oval(x, 0, .9, 4.6, 6), 9.2, 'bone', .6)
    s.lamp(oval(4, 0, .5, 3.8, 6), 8.6, 'tcoil')
    s.lamp(oval(1, 0, .5, 4, 6), 8.6, 'tcoil')
    skull(s, -11, 0, 10, 4, 10, 180, mouth_glow=False)
    throat(s, 6, 0, 1.5, 9)
    return bend(s, .006)


def stalker_hull():
    """Light. Long, low, mid-stride: one forelimb reaching, the other drawn back, hoses running from the
    neck down a bent spine, two dorsal tubes, a vertebral tail swung aside. Its head is the turret."""
    s = Sprite(23)
    vertebrae(s, [(-14, 0), (-22, -3), (-29, -9), (-32, -16), (-29, -22)], 3, 1.1, 7)
    blade(s, -29, -22, 8, 40, 1.9, 7.6)
    for pts in (((-6, 5), (-5, 13), (-12, 17), (-12, 23)), ((-12, 4), (-17, 10), (-24, 12), (-28, 17)),
                ((-4, -5), (-1, -12), (-8, -17), (-6, -23)), ((-12, -4), (-15, -11), (-21, -16), (-27, -16))):
        limb(s, pts, 1.0, 5)
    limb(s, ((4, 4), (10, 12), (20, 15), (29, 12)), 1.3, 7, hook_len=7, bend=-1)
    limb(s, ((3, -4), (5, -11), (12, -14), (15, -10)), 1.3, 7, hook_len=6, bend=1)
    s.add(oval(-3, 0, 13, 7, 2), 8, 'flesh', 3.4)
    blisters(s, ((-13, 4.4, 1.3), (-15, 2.4, .9)), 9)
    ribcage(s, 6, -11, 6, 7.4, 10.4)
    hoses(s, [(9, 0), (0, 3.6), (-12, 3.2)], 11.4, 2)
    for y, a in ((-3, -148), (-5, -128)):
        dorsal_tube(s, -6, y, 8, a, 1.2, 12)
    throat(s, 8, 0, 2, 10)
    return bend(s, .004)


def stalker_top():
    """The head on its neck: the cranium, a third of the body long. The jaws are the weapon."""
    s = Sprite(23)
    s.pivot_z = 12
    vertebrae(s, [(-1, 0), (5, 0)], 2.4, 2.2, 14, 3)
    skull(s, 26, 0, 22, 6.4, 17)
    hoses(s, [(-2, 0), (6, 0), (12, 1)], 18, 2, 1.6, .6)
    return s


def brute_hull():
    """Heavy. A hump of flesh as wide as it is long, heaped with blisters and dorsal tubes; a broad cranium
    low at the front; two huge bone scythes folded forward past it. Slow, and it shows."""
    s = Sprite(32)
    vertebrae(s, [(-24, 0), (-32, 5), (-39, 3), (-45, 8)], 4.4, 1.8, 7)
    blade(s, -44.5, 8, -9, 150, 2.4, 7.6)
    for pts in (((-6, 13), (-3, 23), (-10, 30), (-8, 35)), ((-17, 11), (-23, 20), (-31, 22), (-35, 28)),
                ((-9, -13), (-11, -22), (-18, -27), (-17, -33)), ((-18, -11), (-22, -20), (-31, -24), (-33, -30))):
        limb(s, pts, 1.8, 5)
    s.add(oval(-6, 0, 23, 17, -3), 8, 'flesh', 6)
    blisters(s, ((-21, 10, 2.6), (-24, 6, 1.8), (-18, 13.4, 1.6), (-23, -9, 2.2), (4, 13, 1.6), (-2, -14, 1.4)), 9.5)
    ribcage(s, 9, -20, 7, 14, 11.4, .3)
    hoses(s, [(16, 3), (4, 8), (-12, 9), (-22, 5)], 12.6, 3, 1.4, .7)
    for y, a, L in ((-5, -150, 12), (-9, -128, 10), (6, 140, 11)):
        dorsal_tube(s, -8, y, L, a, 1.7, 14.6)
    for k in (1, -1):
        limb(s, ((10, 11 * k), (16, 21 * k), (26, 23 * k)), 2.6, 9, hook_len=0)
        s.add(poly([(26, 26 * k), (34, 24 * k), (44, 16 * k), (48, 8 * k), (40, 13 * k), (31, 17.6 * k), (25, 20 * k)]),
              10, 'bone', 1.2)
    throat(s, 14, 0, 2.6, 11)
    skull(s, 34, 0, 19, 8.6, 12.4)
    return bend(s, -.003)


def brute_top():
    """The weapon is an organ on its back: a raw pink orifice in a ring of hoses, spines poking out."""
    s = Sprite(32)
    s.pivot_z = 15
    for i in range(8):
        a = math.tau * i / 8
        hoses(s, [(-6 + math.cos(a) * 8, math.sin(a) * 8), (-1 + math.cos(a) * 5, math.sin(a) * 5)], 19, 1, 1, .7)
    s.add(circ(0, 0, 6.6), 20, 'flesh', 4)
    for i in range(9):
        a = math.tau * i / 9
        s.add(poly([(math.cos(a) * 1.6, math.sin(a) * 1.6), (math.cos(a + .3) * 6, math.sin(a + .3) * 6),
                    (math.cos(a - .3) * 6, math.sin(a - .3) * 6)]), 20.8, 'flesh', .6)
    s.add(circ(.4, 0, 2), 19.6, 'pit', .3)
    s.lamp(circ(.4, 0, 1.1), 19.8, 'tlight')
    for a in (10, 40, -25, -55):
        r = math.radians(a)
        s.add(poly([(math.cos(r) * 2 - math.sin(r) * .5, math.sin(r) * 2 + math.cos(r) * .5), (math.cos(r) * 7.4, math.sin(r) * 7.4),
                    (math.cos(r) * 2 + math.sin(r) * .5, math.sin(r) * 2 - math.cos(r) * .5)]), 21.4, 'bone', .3)
    return s


def gorger_hull():
    """Harvester. A gut that walks: a sagging translucent sac full of glowing bio-metal, dark veins over the
    glow, dragged on short legs; a huge lamprey mouth ringed with teeth; feeding hoses from mouth to gut."""
    s = Sprite(27)
    for i, x in enumerate((7, 0, -7, -14)):
        k = (1, .8, 1.1, .9)[i]
        limb(s, ((x, 7), (x + 2, 13 * k), (x - 2, 17 * k)), 1.1, 5, hook_len=3)
        limb(s, ((x, -7), (x - 1, -13 / k), (x - 5, -17 / k)), 1.1, 5, hook_len=3)
    s.add(oval(-10, 2.4, 18, 14, 8), 9, 'flesh', 5)
    s.add(oval(-11, 3, 15, 11.4, 8), 11, 'scrap', 6)
    s.add(oval(-13, 4.4, 10, 7.4, 12), 13, 'scrap2', 4)
    for x, y, r in ((-8, -2, 1.5), (-15, 5.4, 1.4), (-11, 8, 1.0), (-4, 6, 1.1), (-19, 1, 1.1)):
        s.lamp(circ(x, y, r), 13.6, 'core')
    for pts in (((2, 2), (-6, 8), (-16, 12), (-24, 9)), ((2, -2), (-7, -5), (-16, -6), (-25, -1)),
                ((0, 0), (-10, 2), (-20, 0), (-27, 4)), ((-12, 13), (-15, 5), (-12, -5)), ((-20, 12), (-21, 4))):
        tube(s, pts, .45, .3, 13.8, 'flesh', .2)
    hoses(s, [(14, 4), (4, 6), (-4, 9)], 13.4, 2, 1.4, .7)
    hoses(s, [(14, -4), (4, -5), (-4, -6)], 13.4, 1, 1.4, .7)
    ribcage(s, 13, 3, 4, 7, 11)
    s.add(circ(19, 0, 8), 11.6, 'chitin', 4)
    s.add(circ(19.6, 0, 5.6), 10.8, 'flesh', 2)
    s.add(circ(20, 0, 3.4), 10.4, 'pit', .4)
    for ring, r0, n in ((0, 5.4, 12), (1, 3.4, 9)):
        for i in range(n):
            a = math.tau * (i + ring * .5) / n
            cx, cy = 20 + math.cos(a) * r0, math.sin(a) * r0
            s.add(poly([(cx + math.cos(a + 1.6) * .8, cy + math.sin(a + 1.6) * .8), (20 + math.cos(a) * (r0 - 2), math.sin(a) * (r0 - 2)),
                        (cx + math.cos(a - 1.6) * .8, cy + math.sin(a - 1.6) * .8)]), 12 + ring * .2, 'bone', .2)
    s.lamp(circ(20, 0, 1.2), 10.6, 'tcoil')
    throat(s, 8, 0, 1.8, 12)
    return bend(s, .005)


BROOD = {
    'skitter': ('Skitter (Brood scout)', skitter_hull, None, 32),
    'stalker': ('Stalker (Brood light)', stalker_hull, stalker_top, 32),
    'brute': ('Brute (Brood heavy)', brute_hull, brute_top, 32),
    'gorger': ('Gorger (Brood harvester)', gorger_hull, None, 32),
}
