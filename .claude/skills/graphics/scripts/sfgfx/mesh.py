"""3D models: the same part lists, extruded with bevelled edges and written as OBJ + MTL + PNG.

The PNG paints the model with the sprite's own pixels: on the left the part list seen from above
(materials, panel seams, rivets, grime and chips, lit evenly from all sides so the engine's sun can
shade it), on the right one banded swatch per material for the side walls. One texel is one art pixel.
Lights stay flat colours, so the engine can make them glow.
"""
import math

import numpy as np
import shapely
from PIL import Image
from shapely.geometry import Polygon

from . import palette as C
from .pixel import ART, Pixelizer, colour, grain

SWATCH_W, SWATCH_H = 128, 8     # side-wall swatch per material, in texels


def _colour(mat, team):
    if mat == 'team':
        return C.TEAM[team][2], False
    if mat in C.TEAM_LIT:
        return C.TEAM_LIGHT[team][0], True
    if mat in C.LIGHTS:
        return C.LIGHTS[mat], True
    if mat in ('pit', 'bladed'):
        return C.PIT, False
    return C.RAMPS.get(mat, C.RAMPS['dark'])[2], False


def _bottom(sprite, part, is_top, building):
    z, area, mat = part['z'], part['shape'].area, part['mat']
    if part.get('lamp'):
        return z - 1.1
    if building:
        return 0 if z <= 13 else 11
    if is_top:
        return max(z - (3.6 if mat in ('steel', 'dark') and area < 140 else 8), sprite.pivot_z - 1 if area > 60 else z - 3.6)
    return 1 if area > 90 and z < 9.1 else 3 if area > 150 else max(z - 4, 1)


def _bevel(shape, width):
    """The top outline pulled in by `width`, as {outer vertex: inner vertex}, or None if it can't be."""
    inner = shape.buffer(-width, join_style=2, mitre_limit=2.5)
    if inner.geom_type != 'Polygon' or inner.is_empty:
        return None
    outer = list(shape.exterior.coords)[:-1]
    points = list(shapely.geometry.polygon.orient(inner, 1).exterior.coords)[:-1]
    if len(points) != len(outer):
        return None
    near = [min(range(len(points)), key=lambda j: math.dist(points[j], o)) for o in outer]
    if len(set(near)) != len(outer) or any(math.dist(points[j], o) > width * 3 for j, o in zip(near, outer)):
        return None
    return {o: points[j] for o, j in zip(outer, near)}


def faces(sprite, is_top=False, building=False, zscale=.74):
    """Yield (material, [points], side) with X forward, Y up, Z to the right-hand side: Godot's axes,
    facing +X. side: a vertical wall (textured from the material's swatch, not from above)."""
    done = []
    for i, p in enumerate(sprite.parts):
        g, z = p['shape'], p['z']
        if not g.is_valid:          # random rock and wreck outlines can cross themselves
            g = max(getattr(g.buffer(0), 'geoms', [g.buffer(0)]), key=lambda q: q.area)
        if g.area < .6 or p['mat'] in ('scorch', 'soil'):
            continue
        g = shapely.geometry.polygon.orient(Polygon(g.exterior.coords), 1)
        under = max([h for q, h in done if q.contains(g.representative_point())] or [-1])
        flat = p.get('decal') or z <= under + .35
        hi = under + .12 + i * .004 if flat else z
        lo = hi if flat else _bottom(sprite, p, is_top, building)
        o = list(g.exterior.coords)[:-1]
        edge, drop, top = None, 0, g
        if not flat and p['bevel'] >= .9:
            width = min(p['bevel'] * .9, (hi - lo) * .7)
            edge = _bevel(g, width) if width > .4 else None
            if edge:
                drop, top = width, shapely.geometry.polygon.orient(Polygon([edge[v] for v in o]), 1)
                if not top.is_valid:
                    edge, drop, top = None, 0, g
        for t in shapely.constrained_delaunay_triangles(top).geoms:
            tri = list(shapely.geometry.polygon.orient(t, 1).exterior.coords)[:3]
            yield p['mat'], [(x, hi * zscale, y) for x, y in reversed(tri)], False
        if not flat:
            for a, b in zip(o, o[1:] + o[:1]):
                rim = hi - drop
                yield p['mat'], [(a[0], lo * zscale, a[1]), (a[0], rim * zscale, a[1]), (b[0], rim * zscale, b[1]), (b[0], lo * zscale, b[1])], True
                if edge:
                    c, d = edge[a], edge[b]
                    yield p['mat'], [(a[0], rim * zscale, a[1]), (c[0], hi * zscale, c[1]), (d[0], hi * zscale, d[1]), (b[0], rim * zscale, b[1])], False
            done.append((g, z))


def skin(sprite, team):
    """The texture and the half-width (game px) its left part covers."""
    pz = Pixelizer(sprite, ART)
    buf, lit = pz.buf, pz.buf.lit
    even = sum(lit(math.radians(a)) for a in (0, 90, 180, 270)) / 4
    buf.lit = lambda heading=0.0: np.clip(even * 1.06, 0, 1)
    p = pz.at(0)
    rgb, _ = colour(p, team)
    n = p.n
    names = list(C.MATERIALS)
    height = max(n, len(names) * SWATCH_H)
    out = np.zeros((height, n + SWATCH_W, 3))
    out[:n, :n] = np.where(p.solid[..., None], rgb, np.array(_colour('dark', team)[0]) / 255)
    shade = grain(SWATCH_H, SWATCH_W)
    bands = np.array([3, 2, 2, 2, 2, 2, 1, 1])
    for i, name in enumerate(names):
        ramp = C.TEAM[team] if name == 'team' else C.RAMPS.get(name, C.RAMPS['dark'])
        level = np.clip(np.floor(bands[:, None] + (shade - .5) * 1.1 + .5), 0, 4).astype(int)
        out[i * SWATCH_H:(i + 1) * SWATCH_H, n:] = np.array(ramp)[level] / 255
    return Image.fromarray((np.clip(out, 0, 1) * 255).round().astype('uint8')), buf.R, n


def write(sprite, path, team='blue', is_top=False, building=False):
    """Write path.obj, path.mtl and path.png. Units: game px / 10."""
    picture, reach, n = skin(sprite, team)
    picture.save(f'{path}.png')
    width, height = picture.size
    names = list(C.MATERIALS)
    verts, uvs, normals, groups = [], [], [], {}
    for mat, pts, side in faces(sprite, is_top, building):
        (ax, ay, az), (bx, by, bz), (cx, cy, cz) = pts[:3]
        ux, uy, uz, vx, vy, vz = bx - ax, by - ay, bz - az, cx - ax, cy - ay, cz - az
        normal = (uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx)
        size = sum(v * v for v in normal) ** .5
        if size < 1e-9:
            continue
        normals.append([v / size for v in normal])
        if side:                    # along the wall and down it, inside the material's swatch
            lx, lz = pts[0][0], pts[0][2]
            high = max(y for _, y, _ in pts)
            row = names.index(mat) if mat in names else names.index('dark')
            texel = [(n + min(math.dist((x, z), (lx, lz)) * ART, SWATCH_W - .5),
                      row * SWATCH_H + min((high - y) * ART * 1.4, SWATCH_H - .5)) for x, y, z in pts]
        else:                       # from straight above
            texel = [((x + reach) / (2 * reach) * n, (z + reach) / (2 * reach) * n) for x, _, z in pts]
        ids = []
        for (x, y, z), (u, v) in zip(pts, texel):
            verts.append((x / 10, y / 10, z / 10))
            uvs.append((u / width, 1 - v / height))
            ids.append(len(verts))
        groups.setdefault(mat, []).append([f'{i}/{i}/{len(normals)}' for i in ids])
    with open(f'{path}.mtl', 'w') as f:
        for mat in groups:
            rgb, lit = _colour(mat, team)
            if lit:
                c = ' '.join(f'{v / 255:.3f}' for v in rgb)
                f.write(f'newmtl {mat}\nKd {c}\nKs 0 0 0\nKe {c}\n\n')
            else:
                f.write(f'newmtl {mat}\nKd 1 1 1\nKs 0 0 0\nmap_Kd {path.name}.png\n\n')
    with open(f'{path}.obj', 'w') as f:
        f.write(f'mtllib {path.name}.mtl\n')
        f.writelines(f'v {x:.3f} {y:.3f} {z:.3f}\n' for x, y, z in verts)
        f.writelines(f'vt {u:.5f} {v:.5f}\n' for u, v in uvs)
        f.writelines('vn {:.3f} {:.3f} {:.3f}\n'.format(*v) for v in normals)
        for mat, fs in groups.items():
            f.write(f'usemtl {mat}\n')
            f.writelines('f ' + ' '.join(ids) + '\n' for ids in fs)
    return len(verts), sum(map(len, groups.values()))
