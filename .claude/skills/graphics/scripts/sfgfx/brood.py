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


def outlined(s, shape, z, mat, bevel, pad=.7):
    """A shape with a black rim drawn under it, so it separates from what is behind."""
    s.add(shape.buffer(pad), z - .3, 'pit', .2)
    s.add(shape, z, mat, bevel)


def cranium(s, x, y, length, width, z, ang=0.0, jaw=0.0, curve=.06):
    """The faction's signature: a long bone-grey skull, about 3:1, swept back to a flared crest, with a
    dark ridge down the middle, two black socket pits, a jaw line and ivory teeth at the front. jaw > 0
    opens two mandibles that far apart (the Gorger's mouth). curve bends it like a banana."""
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
    s.add(poly([at(-L * .22, -W * .28), at(-L * .72, -W * .36), at(-L * .76, -W * .26), at(-L * .26, -W * .18)]), z + .7, 'cranium', .2)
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


def weak_point(s, x, y, r, z, feeds=()):
    """One swollen team-coloured sac on the back, ringed in black, fed by hoses: where to shoot."""
    for pts in feeds:
        hoses(s, pts, z - .6, 1, 1, .8)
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
    vertebrae(s, [(-7, 0), (-15, 3.5), (-23, 0), (-30, -4.5), (-37, -2), (-41, 2)], 2.4, .9, 6.5)
    hook(s, -41, 2, 150, 5, 1, 7)
    for (x0, y0), mid, knuckle, end in (((5, 6.4), (10, 13), (15, 17), (20, 15)), ((7, 2.6), (14, 6), (21, 7), (25, 4)),
                                        ((7, -1.6), (14, -4.4), (21, -5.4), (25, -2.4)), ((5, -5.8), (10, -12.4), (15, -16.4), (20, -14.4)),
                                        ((-2, 8), (-4, 14), (1, 17), (5, 15))):
        banded(s, [(x0, y0), mid, knuckle, end], 1.9, 1, 6)
    palm = poly([(7, -7.4), (8.4, 0), (7, 7.4), (-2, 8.8), (-8, 6), (-10, 0), (-8, -6), (-2, -8.8)])
    outlined(s, palm, 8, 'cranium', 2.4)
    for x, y in ((6, 6), (7.4, 2.4), (7.4, -1.8), (6, -5.6), (-1, 7.6)):
        s.add(circ(x, y, 1.6), 9.2, 'cranium', 1)
    flank_ribs(s, (2, -2), 7.4, 9.2)
    spine(s, [(5, 0), (-9, 0)], 1.3, 9.6, 4)
    weak_point(s, -3, -2.6, 3.8, 10, feeds=([(5, -4), (0, -4)],))
    drips(s, ((2, 5, .8), (-7, 4, .6)), 9.6)
    return bend(s, .004)


def stalker_hull():
    """Light. Long and low: one oversized mantis claw on the right and a withered stub on the left, two
    thick backward-kneed legs a side, a vertebral tail raised and curled over to one side. The skull
    is the turret."""
    s = Sprite(26)
    banded(s, [(-5, 5), (-13, 10), (-21, 7)], 2.2, 1.1, 6)
    banded(s, [(-12, 4), (-19, 12), (-27, 12)], 2, 1, 6)
    banded(s, [(-6, -5), (-12, -11), (-21, -10)], 2.2, 1.1, 6)
    banded(s, [(-12, -4), (-18, -9), (-26, -6)], 2, 1, 6)
    carapace(s, [(9, 3), (5, 6.4), (-4, 7), (-11, 5), (-15, 1.8), (-15, 0)], 9, ((6, 5), (1, 6.2), (-4, 6.4), (-9, 5)))
    banded(s, [(4, 6), (8, 14), (20, 17), (31, 10)], 2.6, 1.6, 10)
    s.add(poly([(30, 12.6), (38, 9), (41, 2), (35, 6), (30, 8)]).buffer(.4), 10.4, 'cranium', .8)
    banded(s, [(4, -6), (7, -10), (11, -10)], 1.6, 1.2, 9, spur=False)
    flank_ribs(s, (5, 0, -5, -10), 6.4, 10.6)
    spine(s, [(9, 0), (-13, 0)], 1.4, 11.6, 6)
    drips(s, ((-3, 4.4, .8), (-12, -3.6, .6), (2, -5.6, .7)), 11)
    vertebrae(s, [(-13, 0), (-21, -3), (-26, -9), (-24, -16), (-15, -19), (-6, -16)], 3.4, 1.2, 12)
    blade(s, -6, -16, 9, 25, 2, 12.6)
    weak_point(s, -8, 2.4, 4.4, 12.4, feeds=([(8, 2), (0, 5), (-5, 4)], [(8, -2), (-1, -5), (-6, 1)]))
    return bend(s, .003)


def stalker_top():
    """The skull on a short neck, 40% of the body: the jaws are the weapon."""
    s = Sprite(26)
    s.pivot_z = 12
    vertebrae(s, [(-2, 0), (5, 0)], 2.6, 2.4, 14, 3)
    cranium(s, 29, 0, 27, 4.8, 17, curve=.08)
    return s


def brute_hull():
    """Heavy. Head forward, hump behind: a huge skull low at the front between two scythes (the right
    one bigger), a lumped shoulder, a black wet hump of blisters and dorsal tubes, three thick legs a
    side and a heavy tail."""
    s = Sprite(36)
    vertebrae(s, [(-22, 0), (-30, 5), (-38, 2), (-45, 7), (-50, 3)], 5, 1.8, 7)
    blade(s, -49.5, 3, -9, 170, 2.4, 7.6)
    for pts in (((-4, 13), (-12, 21), (-22, 19)), ((-15, 12), (-24, 19), (-32, 15)),
                ((-5, -13), (-13, -19), (-23, -17)), ((-16, -11), (-25, -15), (-32, -11))):
        banded(s, list(pts), 3, 1.5, 6)
    body = poly([(14, 9), (8, 16), (-6, 19), (-18, 15), (-24, 7), (-25, 0), (-24, -7), (-18, -15), (-6, -19), (8, -16), (14, -9)])
    outlined(s, body, 9, 'chitin', 3)
    s.add(oval(-6, 0, 14, 9, -4), 11, 'chitin', 5)
    flank_ribs(s, (10, 4, -2, -8, -14), 17, 10.6)
    blisters(s, ((-19, 9, 2.8), (-21, 4.4, 1.8), (-17, 13, 1.8), (-19, -10, 2.2), (4, 15, 2.6), (8, 13, 1.6)), 11.4)
    drips(s, ((-6, -12, .9), (-12, 8, .8), (0, -6, .7)), 12)
    hoses(s, [(13, -5), (2, -9), (-12, -9), (-20, -4)], 12, 3, 1.5, .75)
    hoses(s, [(13, 4), (2, 5), (-8, 3)], 12.6, 2, 1.5, .75)
    spine(s, [(14, 0), (-22, 0)], 2, 14.6, 7)
    weak_point(s, -17, -6, 5, 15.4, feeds=([(10, -9), (-4, -12), (-13, -10)],))
    for y, a, L in ((-6, -150, 11), (-11, -125, 9), (8, 150, 10)):
        dorsal_tube(s, -12, y, L, a, 1.8, 14)
    for k, big in ((1, 1.25), (-1, .9)):
        banded(s, [(10, 12 * k), (16, 20 * k), (25 * big, 22 * k)], 3.2, 2.4, 10, spur=False)
        sc = poly([(24, 24 * k), (33, 23 * k), (44, 16 * k), (50, 7 * k), (41, 12 * k), (31, 17 * k), (24, 19 * k)])
        outlined(s, affinity.scale(sc, big, big, origin=(24, 21 * k)), 11, 'cranium', 1.2)
    cranium(s, 42, 0, 30, 8.4, 13, curve=-.05)
    return bend(s, -.003)


def brute_top():
    """The weapon is an organ on the hump, behind the head: a lumpy wet mound with a puckered orifice,
    three hoses plugged into it from behind, spines poking out of the hole."""
    s = Sprite(36)
    s.pivot_z = 15
    for y in (-3, 0, 3):
        hoses(s, [(-20, y * 1.8), (-14, y * 1.2), (-9, y * .6)], 18.6, 1, 1, .8)
    mound = poly([(0, 0), (-2, 5), (-7, 7.4), (-13, 6), (-15, 1), (-13, -5), (-8, -7.6), (-3, -5.4)])
    outlined(s, mound, 20, 'chitin', 4)
    blisters(s, ((-11, 4.4, 1.6), (-12, -3.6, 1.2)), 21)
    for i in range(7):
        a = math.tau * i / 7
        s.add(poly([(-4 + math.cos(a) * 1.4, math.sin(a) * 1.4), (-4 + math.cos(a + .35) * 4.2, math.sin(a + .35) * 4.2),
                    (-4 + math.cos(a - .35) * 4.2, math.sin(a - .35) * 4.2)]), 21.4, 'flesh', .5)
    s.add(circ(-3.6, 0, 1.8), 20.4, 'pit', .3)
    s.lamp(circ(-3.6, 0, 1.2), 20.6, 'tlight')
    s.fans.append((-5, 0, 5))
    for a in (5, 35, -30):
        r = math.radians(a)
        s.add(poly([(-4 + math.cos(r) * 1.4 - math.sin(r) * .5, math.sin(r) * 1.4 + math.cos(r) * .5), (-4 + math.cos(r) * 7.4, math.sin(r) * 7.4),
                    (-4 + math.cos(r) * 1.4 + math.sin(r) * .5, math.sin(r) * 1.4 - math.cos(r) * .5)]), 22, 'cranium', .3)
    return s


def gorger_hull():
    """Harvester. A gut that walks: a pear-shaped sac of glowing bio-metal caged by ivory rib bars, hoses
    plugged into it, dragged on short thick legs; in front a long skull whose jaws hang wide open."""
    s = Sprite(30)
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
    weak_point(s, -23, -3, 3, 14.6, feeds=([(-6, -10), (-16, -9), (-21, -6)],))
    vertebrae(s, [(4, 0), (10, 0)], 4.4, 4.4, 10, 3)
    cranium(s, 30, 0, 22, 6, 12, jaw=5)
    return bend(s, .005)


BROOD = {
    'skitter': ('Skitter (Brood scout)', skitter_hull, None, 32),
    'stalker': ('Stalker (Brood light)', stalker_hull, stalker_top, 32),
    'brute': ('Brute (Brood heavy)', brute_hull, brute_top, 32),
    'gorger': ('Gorger (Brood harvester)', gorger_hull, None, 32),
}
