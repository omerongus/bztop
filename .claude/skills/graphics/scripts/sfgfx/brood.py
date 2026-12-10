"""The Brood: aliens born of bio-metal (the scrap itself). Drafts for review, not in the game yet.

Read at game size first: the pale cranium is the biggest and brightest shape (about 40% of the body),
outlined in black so it separates from the body; the outline is skull and spine, not legs. Limbs are
few, folded tight to the flanks, banded, with flat ridged joints (never balls). The body is silver chitin
and bone over black recesses; flesh shows only as slivers. One lit weak point on the back.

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


def outlined(s, shape, z, mat, bevel, pad=.7):
    """A shape with a black rim drawn under it, so it separates from what is behind."""
    s.add(shape.buffer(pad), z - .3, 'pit', .2)
    s.add(shape, z, mat, bevel)


def cranium(s, x, y, length, width, z, ang=0.0, jaw=0.0, curve=.06):
    """The faction's signature: a long pale glossy banana of a skull, a black rim, a white specular streak,
    ivory teeth under the front lip. jaw > 0 opens two mandibles that far apart (the Gorger's mouth).
    curve bends it sideways like a banana."""
    a = math.radians(ang)
    ca, sa = math.cos(a), math.sin(a)

    def at(u, v):
        v = v + curve * u * u / max(length, 1)
        return x + ca * u - sa * v, y + sa * u + ca * v
    half = [(0, 0), (-length * .07, width * .32), (-length * .2, width * .72), (-length * .4, width), (-length * .65, width * .95),
            (-length * .86, width * .72), (-length, width * .36), (-length * 1.04, 0)]
    dome = poly([at(u, v) for u, v in half + [(u, -v) for u, v in reversed(half[1:-1])]])
    if jaw:
        for k in (1, -1):
            m = poly([at(-length * .1, k * width * .3), at(length * .25, k * (width * .5 + jaw)), at(length * .45, k * (jaw * .6)),
                      at(length * .2, k * jaw * .7), at(-length * .05, k * width * .1)])
            outlined(s, m, z - 1, 'cranium', .8, .5)
    s.add(poly([at(2.2, 0), at(-length * .06, width * .8), at(-length * .22, width * .6), at(-length * .22, -width * .6),
                at(-length * .06, -width * .8)]), z - 2, 'pit', .2)
    s.lamp(poly([at(.8, 0), at(-length * .12, width * .35), at(-length * .12, -width * .35)]), z - 1.6, 'tcoil')
    for v in (-.6, -.3, 0, .3, .6):
        s.add(poly([at(-length * .02, width * v - .5), at(1.9 - abs(v) * 1.6, width * v * .85), at(-length * .02, width * v + .5)]),
              z - .8, 'bone', .2)
    outlined(s, dome, z, 'cranium', width * 1.1)
    s.add(poly([at(-length * .12, -width * .32), at(-length * .78, -width * .4), at(-length * .84, -width * .28),
                at(-length * .16, -width * .2)]), z + .7, 'bone', .2)
    for u in (.82, .89, .95):
        s.add(poly([at(-length * u, -width * .45), at(-length * (u + .035), 0), at(-length * u, width * .45),
                    at(-length * (u + .02), 0)]), z + .4, 'chitin', .3)
    for k in (1, -1):
        for i in range(6):
            u = .3 + i * .1
            s.add(poly([at(-length * u, k * width * .62), at(-length * (u + .03), k * width * .98),
                        at(-length * (u + .05), k * width * .92), at(-length * (u + .02), k * width * .6)]), z + .3, 'chitin', .2)


def banded(s, pts, w0, w1, z, spur=True):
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
        s.add(oval(x, y, .6, w0 * 1.4, math.degrees(a)), z + .5, 'bone', .3)
        if spur:
            out = math.atan2(y - (py + ny) / 2, x - (px + nx) / 2)
            s.add(poly([(x + math.cos(out + 1.4) * w0 * .7, y + math.sin(out + 1.4) * w0 * .7),
                        (x + math.cos(out) * w0 * 3, y + math.sin(out) * w0 * 3),
                        (x + math.cos(out - 1.4) * w0 * .7, y + math.sin(out - 1.4) * w0 * .7)]), z + .3, 'bone', .2)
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
                    (x - .6, -w * .5), (x - 1.6, -w * .9), (x - .8, -w), (x + .6, -w * .55)]), z + .8, 'bone', .5)


def weak_point(s, x, y, r, z):
    """Lit sac on the back: where to shoot, and it lights the ground in team colour."""
    s.fans.append((x, y, r * 2.4))
    outlined(s, circ(x, y, r), z, 'flesh', r * .6, .5)
    s.lamp(circ(x, y, r * .62), z + .4, 'tcoil')
    s.lamp(circ(x - r * .2, y - r * .2, r * .3), z + .7, 'tlight')


# ---------------------------------------------------------------- units


def skitter_hull():
    """Scout. A hand that runs: a pale palm, four long finger bones fanned forward, a thumb, a ribbed whip
    tail. From above you can tell it is fast because it is all reach and almost no body."""
    s = Sprite(22)
    vertebrae(s, [(-6, 0), (-14, 2.5), (-22, 0), (-29, -3.5), (-35, -1)], 2.2, .9, 6.5)
    hook(s, -35, -1, 175, 5, .9, 7)
    for ang, L in ((-44, 17), (-15, 21), (14, 21), (43, 17)):
        a = math.radians(ang)
        x0, y0 = 4 + math.cos(a) * 3, math.sin(a) * 4
        mid = (x0 + math.cos(a) * L * .5, y0 + math.sin(a) * L * .5)
        end = (x0 + math.cos(a - .25 * math.copysign(1, ang)) * L, y0 + math.sin(a - .25 * math.copysign(1, ang)) * L)
        banded(s, [(x0, y0), mid, end], 1.6, .8, 6, spur=False)
    banded(s, [(-1, 5), (-6, 11), (-2, 16)], 1.5, .8, 6, spur=False)
    palm = poly([(7, -6), (8, 0), (7, 6), (0, 6.4), (-6, 4), (-8, 0), (-6, -4), (0, -6.4)])
    outlined(s, palm, 8.5, 'cranium', 2.4)
    for ang in (-44, -15, 14, 43):
        a = math.radians(ang)
        s.add(circ(4 + math.cos(a) * 3.4, math.sin(a) * 4.6, 1.5), 9.6, 'cranium', 1)
    for x in (3.4, .4, -2.6):
        s.add(oval(x, 0, .5, 4.4), 10.6, 'chitin', .2)
    s.lamp(oval(-1, 0, 1.3, 2.4), 10.4, 'tcoil')
    s.fans.append((-1, 0, 4))
    s.add(poly([(-4, -2.4), (-6.4, 0), (-4, 2.4), (-5, 0)]), 10.8, 'bone', .2)
    return bend(s, .005)


def stalker_hull():
    """Light. The outline is skull and spine: a slim silver thorax, mantis forearms folded beside the
    head, backward-kneed hind legs tight to the flanks, a vertebral tail curling to one side. The cranium
    is the turret."""
    s = Sprite(24)
    vertebrae(s, [(-12, 0), (-20, -2.5), (-27, -8), (-29, -15), (-25, -21)], 3, 1.1, 7)
    blade(s, -25, -21, 8, 40, 1.9, 7.6)
    banded(s, [(-6, 5), (-14, 9), (-21, 6)], 1.5, .8, 6)
    banded(s, [(-7, -5), (-13, -10), (-21, -9)], 1.5, .8, 6)
    banded(s, [(4, 5), (2, 10), (14, 11), (23, 7)], 1.6, .9, 7)
    banded(s, [(4, -5), (6, -9), (16, -10), (24, -6)], 1.6, .9, 7)
    carapace(s, [(9, 2.5), (5, 5.6), (-4, 6.4), (-11, 4.4), (-14, 1.6), (-14, 0)], 9,
             ((6, 4.6), (1, 5.6), (-4, 5.8), (-9, 4.4)))
    hoses(s, [(8, -2), (-2, -4.6), (-12, -3)], 11.4, 2, 1.3, .65)
    weak_point(s, -10, 1.6, 2.3, 11.6)
    return bend(s, .004)


def stalker_top():
    """The cranium on a short neck: 40% of the body, pale. The jaws are the weapon."""
    s = Sprite(24)
    s.pivot_z = 12
    vertebrae(s, [(-2, 0), (5, 0)], 2.4, 2.2, 14, 3)
    cranium(s, 29, 0, 26, 5.2, 17)
    return s


def brute_hull():
    """Heavy. A broad silver wedge with a hump of blisters and dorsal tubes; a wide crowned cranium low at
    the front; two huge bone scythes past it, the right one bigger. Thick limbs folded tight."""
    s = Sprite(34)
    vertebrae(s, [(-22, 0), (-30, 5), (-37, 3), (-43, 8)], 4.4, 1.8, 7)
    blade(s, -42.5, 8, -9, 150, 2.4, 7.6)
    for pts in (((-4, 13), (-12, 20), (-22, 18)), ((-16, 11), (-24, 16), (-31, 13)),
                ((-5, -13), (-13, -19), (-23, -17)), ((-16, -11), (-25, -15), (-31, -11))):
        banded(s, list(pts), 2.6, 1.4, 6)
    carapace(s, [(14, 8), (8, 16), (-6, 19), (-18, 15), (-24, 7), (-25, 0)], 9,
             ((8, 13), (2, 15.6), (-4, 16.4), (-10, 15.4), (-16, 12.4)))
    blisters(s, ((-19, 9, 2.4), (-21, 5.4, 1.6), (-18, -10, 2), (3, 15, 1.4)), 11.4)
    hoses(s, [(13, 5), (2, 9), (-12, 9), (-20, 4)], 12, 3, 1.4, .7)
    for y, a, L in ((-6, -150, 11), (-10, -128, 9), (7, 150, 10)):
        dorsal_tube(s, -10, y, L, a, 1.7, 14)
    for k, big in ((1, 1.2), (-1, .95)):
        banded(s, [(10, 12 * k), (16, 20 * k), (25 * big, 22 * k)], 2.8, 2.2, 10, spur=False)
        sc = poly([(24, 24 * k), (33, 23 * k), (44, 16 * k), (50, 7 * k), (41, 12 * k), (31, 17 * k), (24, 19 * k)])
        outlined(s, affinity.scale(sc, big, big, origin=(24, 21 * k)), 11, 'bone', 1.2)
    cranium(s, 40, 0, 26, 8, 13, curve=-.05)
    for y in (-8, -4, 4, 8):
        s.add(poly([(20 - abs(y) * .3, y), (13, y * 1.6), (17, y * 1.1)]), 13.4, 'cranium', .3)
    return bend(s, -.003)


def brute_top():
    """The weapon is an organ on its back: a lumpy flesh mound with a puckered orifice, three hoses
    plugged into it from behind, spines poking out of the hole."""
    s = Sprite(34)
    s.pivot_z = 15
    for y in (-3, 0, 3):
        hoses(s, [(-14, y * 1.8), (-8, y * 1.2), (-3, y * .6)], 18.6, 1, 1, .8)
    mound = poly([(6, 0), (4, 5), (-1, 7.4), (-7, 6), (-9, 1), (-7, -5), (-2, -7.6), (3, -5.4)])
    outlined(s, mound, 20, 'flesh', 4)
    blisters(s, ((-5, 4.4, 1.6), (-6, -3.6, 1.2)), 21)
    for i in range(7):
        a = math.tau * i / 7
        s.add(poly([(2 + math.cos(a) * 1.4, math.sin(a) * 1.4), (2 + math.cos(a + .35) * 4.2, math.sin(a + .35) * 4.2),
                    (2 + math.cos(a - .35) * 4.2, math.sin(a - .35) * 4.2)]), 21.4, 'flesh', .5)
    s.add(circ(2.4, 0, 1.8), 20.4, 'pit', .3)
    s.lamp(circ(2.4, 0, 1.1), 20.6, 'tlight')
    s.fans.append((1, 0, 5))
    for a in (5, 35, -30):
        r = math.radians(a)
        s.add(poly([(2 + math.cos(r) * 1.4 - math.sin(r) * .5, math.sin(r) * 1.4 + math.cos(r) * .5), (2 + math.cos(r) * 7.4, math.sin(r) * 7.4),
                    (2 + math.cos(r) * 1.4 + math.sin(r) * .5, math.sin(r) * 1.4 - math.cos(r) * .5)]), 22, 'bone', .3)
    return s


def gorger_hull():
    """Harvester. A gut that walks: a pear-shaped sac of glowing bio-metal caged by ivory rib bars, hoses
    plugged into it, dragged on short folded legs; in front a pale cranium whose jaws hang wide open."""
    s = Sprite(28)
    for x, k in ((4, 1), (-4, 1.1), (-12, .9)):
        banded(s, [(x, 8), (x - 5, 13 * k), (x - 11, 12 * k)], 1.5, .8, 6)
        banded(s, [(x, -8), (x - 4, -12 / k), (x - 10, -13 / k)], 1.5, .8, 6)
    sac = poly([(4, 0), (2, 8), (-6, 13), (-16, 14), (-25, 9), (-28, 1), (-26, -8), (-17, -12), (-6, -11), (2, -7)])
    outlined(s, sac, 9, 'flesh', 5)
    s.add(sac.buffer(-2.2), 11, 'scrap', 5)
    s.add(oval(-14, 2.6, 8, 6, 10), 13, 'scrap2', 3.4)
    for x, y, r in ((-9, -2, 1.5), (-16, 5.4, 1.4), (-12, 8, 1.0), (-5, 5, 1.1), (-20, 0, 1.1)):
        s.lamp(circ(x, y, r), 13.6, 'core')
    for x in (-2, -8, -14, -20, -25):
        w = (11, 13, 13, 11, 7)[(-x) // 6 if x > -24 else 4]
        tube(s, [(x + 1, -w), (x - 1, -w * .4), (x - 1.4, 0), (x - 1, w * .4), (x + 1, w)], .8, .8, 14.6, 'bone', .5)
    hoses(s, [(10, 3), (2, 6), (-6, 10)], 13.6, 2, 1.4, .7)
    hoses(s, [(10, -3), (1, -6), (-7, -9)], 13.6, 1, 1.4, .7)
    weak_point(s, -24, -3, 2, 13)
    vertebrae(s, [(4, 0), (10, 0)], 4.4, 4.4, 10, 3)
    cranium(s, 26, 0, 18, 5.6, 12, jaw=4.6)
    return bend(s, .005)


BROOD = {
    'skitter': ('Skitter (Brood scout)', skitter_hull, None, 32),
    'stalker': ('Stalker (Brood light)', stalker_hull, stalker_top, 32),
    'brute': ('Brute (Brood heavy)', brute_hull, brute_top, 32),
    'gorger': ('Gorger (Brood harvester)', gorger_hull, None, 32),
}
