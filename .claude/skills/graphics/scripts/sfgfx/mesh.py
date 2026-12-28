"""First-person models: the same part lists, extruded and written as OBJ + MTL."""
import shapely
from shapely.geometry import Polygon

from . import palette as C


def _colour(mat, team):
    if mat in C.TEAM_PAINT:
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


def faces(sprite, is_top=False, building=False, zscale=.74):
    """Yield (material, [points]) with X forward, Y up, Z to the right-hand side: Godot's axes, facing +X."""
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
        for t in shapely.constrained_delaunay_triangles(g).geoms:
            tri = list(shapely.geometry.polygon.orient(t, 1).exterior.coords)[:3]
            yield p['mat'], [(x, hi * zscale, y) for x, y in reversed(tri)]
        if not flat:
            for a, b in zip(o, o[1:] + o[:1]):
                yield p['mat'], [(a[0], lo * zscale, a[1]), (a[0], hi * zscale, a[1]), (b[0], hi * zscale, b[1]), (b[0], lo * zscale, b[1])]
            done.append((g, z))


def write(sprite, path, team='blue', is_top=False, building=False):
    """Write path.obj and path.mtl. Units: game px / 10."""
    verts, normals, groups = [], [], {}
    for mat, pts in faces(sprite, is_top, building):
        (ax, ay, az), (bx, by, bz), (cx, cy, cz) = pts[:3]
        ux, uy, uz, vx, vy, vz = bx - ax, by - ay, bz - az, cx - ax, cy - ay, cz - az
        n = (uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx)
        size = sum(v * v for v in n) ** .5
        if size < 1e-9:
            continue
        normals.append([v / size for v in n])
        ids = []
        for x, y, z in pts:
            verts.append((x / 10, y / 10, z / 10))
            ids.append(len(verts))
        groups.setdefault(mat, []).append([f'{i}//{len(normals)}' for i in ids])
    with open(f'{path}.mtl', 'w') as f:
        for mat in groups:
            rgb, lit = _colour(mat, team)
            c = ' '.join(f'{v / 255:.3f}' for v in rgb)
            f.write(f'newmtl {mat}\nKd {c}\nKs 0 0 0\n' + (f'Ke {c}\n' if lit else '') + '\n')
    with open(f'{path}.obj', 'w') as f:
        f.write(f'mtllib {path.name}.mtl\n')
        f.writelines(f'v {x:.3f} {y:.3f} {z:.3f}\n' for x, y, z in verts)
        f.writelines('vn {:.3f} {:.3f} {:.3f}\n'.format(*n) for n in normals)
        for mat, fs in groups.items():
            f.write(f'usemtl {mat}\n')
            f.writelines('f ' + ' '.join(ids) + '\n' for ids in fs)
    return len(verts), sum(map(len, groups.values()))
