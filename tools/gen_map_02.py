#!/usr/bin/env python3
"""Generates world/map_02.tscn ("Shattered Basin"), the large map.

The map is point-symmetric for fairness: every feature listed for Blue's half
is also placed mirrored through the centre (p -> -p) for Red, so both sides
get the same ground. Features on the centre line are listed once in CENTRE.
Edit the lists and run:  python3 tools/gen_map_02.py
Scrap stays scarce (about 1.35x map_01's total over ~3.3x the area); the big
fields sit in the contested passes and the central corridor.
"""
import math
import random

HALF_W, HALF_H = 3600, 2200          # playable area: x in ±3600, y in ±2200
FOUNDRY_X = 3200

# Blue's half: (name, kind, position, params). Mirrored for Red.
BLUE = [
    # Walls (too steep to drive; height about the radius) and climbs (slow;
    # about half), a gap in the middle of the base line and round the ends.
    ("RidgeBaseN", "ridge", (-2650, -1010), dict(to=(0, 500), r=140, h=220)),
    ("RidgeBaseS", "ridge", (-2650, 510), dict(to=(0, 500), r=140, h=220)),
    ("RocksForwardN", "ridge", (-2220, -1550), dict(to=(140, 0), r=150, h=68)),
    ("PeakMidN", "hill", (-1050, -520), dict(r=190, h=85)),
    ("RidgeMidS", "ridge", (-1160, 760), dict(to=(120, 0), r=150, h=68)),
    ("SpurW", "ridge", (-1650, -330), dict(to=(0, 160), r=130, h=158)),
    ("PassBarN", "ridge", (-380, -1640), dict(to=(0, 240), r=110, h=134)),
    ("PeakFlank", "hill", (-1550, 1150), dict(r=250, h=300)),
    ("RidgeCentre", "ridge", (-130, -560), dict(to=(260, 0), r=200, h=300)),
    # Plateaus to hold, each with a ramp at either end.
    ("PlateauPass", "mesa", (-750, -1350), dict(r=230, h=75, flank=0.3)),
    ("PlateauPassRampW", "ramp", (-880, -1350), dict(to=(-230, 0), r=110, h=75)),
    ("PlateauPassRampE", "ramp", (-620, -1350), dict(to=(230, 0), r=110, h=75)),
    ("PlateauFlank", "mesa", (-1900, 600), dict(r=200, h=65, flank=0.3)),
    ("PlateauFlankRampW", "ramp", (-2010, 600), dict(to=(-210, 0), r=100, h=65)),
    ("PlateauFlankRampE", "ramp", (-1790, 600), dict(to=(210, 0), r=100, h=65)),
    # Rolling ground, all drivable.
    ("RiseHome", "hill", (-2950, 330), dict(r=420, h=60)),
    ("RiseForward", "hill", (-1500, -1050), dict(r=380, h=55)),
    ("RiseMid", "hill", (-620, 330), dict(r=350, h=50)),
    ("RiseNorth", "hill", (-1000, -1950), dict(r=300, h=50)),
    # Surface terrain; the lake lies in a hollow.
    ("LakeBed", "crater", (-1450, -1750), dict(r=300, h=35)),
    ("RubbleBase", "zone", (-2950, -1050), dict(type="rubble", r=140, seed=1)),
    ("RubbleMidS", "zone", (-650, 1000), dict(type="rubble", r=170, seed=2)),
    ("RubbleFlank", "zone", (-2250, 1350), dict(type="rubble", r=150, seed=3)),
    ("SwampDirect", "zone", (-1300, 120), dict(type="swamp", r=230, seed=4, squash=0.7)),
    ("LakeNorth", "zone", (-1450, -1750), dict(type="lake", r=210, seed=5)),
    # Scrap: home, forward, and the north pass (its mirror is the south pass).
    ("FieldHomeA", "field", (-3000, -1500), dict(pieces=12, radius=110)),
    ("FieldHomeB", "field", (-3000, 1500), dict(pieces=8, radius=100)),
    ("FieldForwardN", "field", (-1900, -1050), dict(pieces=12, radius=120)),
    ("FieldForwardS", "field", (-1950, 1100), dict(pieces=10, radius=110)),
    ("FieldPass", "field", (0, -1500), dict(pieces=18, radius=150)),
]
# On the centre line: listed once.
CENTRE = [
    ("FieldCorridor", "field", (0, 0), dict(pieces=16, radius=140)),
]

TERRAIN = {"rubble": "21_rubble", "swamp": "22_swamp", "lake": "24_lake"}
FORMS = {"hill": 0, "ridge": 1, "mesa": 2, "crater": 3, "ramp": 4}


def blob(r, seed, squash=1.0, n=11):
    """An irregular round polygon of radius ~r (deterministic)."""
    rng = random.Random(seed)
    pts = []
    for i in range(n):
        a = math.tau * i / n
        k = rng.uniform(0.78, 1.12)
        pts.append((round(math.cos(a) * r * k), round(math.sin(a) * r * k * squash)))
    return pts


def mirrored(items):
    out = []
    for name, kind, (x, y), params in items:
        p = dict(params)
        if "seed" in p:
            p["mirror"] = True
        if "to" in p:
            p["to"] = (-p["to"][0], -p["to"][1])
        out.append((name + "Red", kind, (-x, -y), p))
    return out


def vec(x, y):
    return "Vector2(%g, %g)" % (x, y)


def node(name, typ, parent, lines):
    head = '[node name="%s" type="%s" parent="%s"]' % (name, typ, parent)
    return "\n".join([head] + lines) + "\n"


def build():
    out = []
    ext = [
        ('Script', 'res://world/ground.gd', '1_grid'),
        ('Script', 'res://world/block.gd', '2_block'),
        ('Script', 'res://world/nav_region.gd', '3_nav'),
        ('PackedScene', 'res://buildings/foundry.tscn', '4_foundry'),
        ('Script', 'res://economy/scrap_field.gd', '5_field'),
        ('Script', 'res://systems/respawner.gd', '6_respawner'),
        ('PackedScene', 'res://units/tank.tscn', '7_tank'),
        ('PackedScene', 'res://units/harvester.tscn', '8_harvester'),
        ('Resource', 'res://data/ai/default_ai.tres', '9_ai'),
        ('Script', 'res://ai/commander/commander_ai.gd', '10_commander'),
        ('Resource', 'res://data/ai/commander_normal.tres', '11_cprofile'),
        ('PackedScene', 'res://world/match_systems.tscn', '12_systems'),
        ('Script', 'res://world/terrain/terrain_zone.gd', '20_zone'),
        ('Resource', 'res://data/terrain/rubble.tres', '21_rubble'),
        ('Resource', 'res://data/terrain/swamp.tres', '22_swamp'),
        ('Resource', 'res://data/terrain/lake.tres', '24_lake'),
        ('Script', 'res://world/terrain/height_feature.gd', '30_height'),
    ]
    out.append('[gd_scene load_steps=%d format=3]\n' % (len(ext) + 1))
    for t, path, i in ext:
        out.append('[ext_resource type="%s" path="%s" id="%s"]' % (t, path, i))
    out.append('')
    area = "Rect2(%d, %d, %d, %d)" % (-HALF_W, -HALF_H, 2 * HALF_W, 2 * HALF_H)
    out.append('[node name="Map02" type="Node2D"]\n')
    out.append(node("Ground", "Node2D", ".", ['script = ExtResource("1_grid")', "area = " + area]))
    items = BLUE + mirrored(BLUE) + CENTRE
    out.append('[node name="Heights" type="Node2D" parent="."]\n')
    for name, kind, (x, y), p in items:
        if kind in FORMS:
            lines = ["position = " + vec(x, y), 'script = ExtResource("30_height")', "form = %d" % FORMS[kind],
                     "radius = %g" % p["r"], "height = %g" % p["h"]]
            if "to" in p:
                lines.append("to = " + vec(*p["to"]))
            if "flank" in p:
                lines.append("flank = %g" % p["flank"])
            out.append(node(name, "Node2D", "Heights", lines))
    out.append('[node name="Terrain" type="Node2D" parent="."]\n')

    def zone_lines(kind_params, mirror):
        pts = blob(kind_params["r"], kind_params["seed"], kind_params.get("squash", 1.0))
        if mirror:
            pts = [(-x, -y) for x, y in pts]
        flat = ", ".join("%d, %d" % p for p in pts)
        return ['script = ExtResource("20_zone")', 'type = ExtResource("%s")' % TERRAIN[kind_params["type"]],
                "polygon = PackedVector2Array(%s)" % flat]

    for name, kind, (x, y), p in items:
        if kind == "zone" and p["type"] != "lake":
            out.append(node(name, "Node2D", "Terrain", ["position = " + vec(x, y)] + zone_lines(p, p.get("mirror"))))
    out.append(node("Nav", "NavigationRegion2D", ".", ['script = ExtResource("3_nav")', "bounds = " + area]))
    out.append('[node name="Walls" type="Node2D" parent="Nav"]\n')
    walls = [("North", (0, -HALF_H - 32), (2 * HALF_W + 128, 64)), ("South", (0, HALF_H + 32), (2 * HALF_W + 128, 64)),
             ("West", (-HALF_W - 32, 0), (64, 2 * HALF_H)), ("East", (HALF_W + 32, 0), (64, 2 * HALF_H))]
    for name, (x, y), (w, h) in walls:
        out.append(node(name, "StaticBody2D", "Nav/Walls", ["position = " + vec(x, y), 'script = ExtResource("2_block")',
                                                             "size = " + vec(w, h), "style = 1"]))
    out.append('[node name="Terrain" type="Node2D" parent="Nav"]\n')
    for name, kind, (x, y), p in items:
        if kind == "zone" and p["type"] == "lake":  # blocking zones live under Nav
            out.append(node(name, "Node2D", "Nav/Terrain", ["position = " + vec(x, y)] + zone_lines(p, p.get("mirror"))))
    out.append('[node name="Bases" type="Node2D" parent="Nav"]\n')
    out.append('[node name="BlueFoundry" parent="Nav/Bases" instance=ExtResource("4_foundry")]\nposition = %s\n' % vec(-FOUNDRY_X, 0))
    out.append('[node name="RedFoundry" parent="Nav/Bases" instance=ExtResource("4_foundry")]\nposition = %s\nteam = 2\n'
               'exit_offset = Vector2(-110, 0)\nrally_offset = Vector2(-240, 0)\n' % vec(FOUNDRY_X, 0))
    out.append('[node name="Scrap" type="Node2D" parent="."]\n')
    for name, kind, (x, y), p in items:
        if kind == "field":
            out.append(node(name, "Node2D", "Scrap", ["position = " + vec(x, y), 'script = ExtResource("5_field")',
                                                       "max_pieces = %d" % p["pieces"], "radius = %.1f" % p["radius"]]))
    out.append('[node name="Spawns" type="Node2D" parent="."]\n')
    out.append(node("PlayerSpawn", "Marker2D", "Spawns", ["position = " + vec(-FOUNDRY_X + 190, -40), 'script = ExtResource("6_respawner")',
                                                          'unit_scene = ExtResource("7_tank")', "controller_kind = 1"]))
    # Online 1v1: where the guest's tank appears (off in single player).
    out.append(node("RedPlayerSpawn", "Marker2D", "Spawns", ["position = " + vec(FOUNDRY_X - 190, 40), 'script = ExtResource("6_respawner")',
                                                             'unit_scene = ExtResource("7_tank")', "team = 2", "controller_kind = 3",
                                                             "enabled = false"]))
    out.append(node("BlueHarvester", "Marker2D", "Spawns", ["position = " + vec(-FOUNDRY_X + 150, 220), 'script = ExtResource("6_respawner")',
                                                            'unit_scene = ExtResource("8_harvester")', "controller_kind = 2",
                                                            'ai_profile = ExtResource("9_ai")', "respawn = false"]))
    out.append(node("RedHarvester", "Marker2D", "Spawns", ["position = " + vec(FOUNDRY_X - 150, -220), 'script = ExtResource("6_respawner")',
                                                           'unit_scene = ExtResource("8_harvester")', "team = 2", "controller_kind = 2",
                                                           'ai_profile = ExtResource("9_ai")', "respawn = false"]))
    out.append(node("RedCommander", "Node", ".", ['script = ExtResource("10_commander")', "team = 2", 'profile = ExtResource("11_cprofile")']))
    out.append('[node name="MatchSystems" parent="." instance=ExtResource("12_systems")]\nmap_bounds = %s\n' % area)
    return "\n".join(out)


if __name__ == "__main__":
    total = sum(p["pieces"] for _, k, _, p in BLUE if k == "field") * 2 + sum(p["pieces"] for _, k, _, p in CENTRE if k == "field")
    with open("world/map_02.tscn", "w") as f:
        f.write(build())
    print("world/map_02.tscn written; scrap pieces:", total)
