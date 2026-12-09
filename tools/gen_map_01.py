#!/usr/bin/env python3
"""Writes the relief of world/map_01.tscn ("The Crossing"): its "Heights" node.

The rest of that scene (zones, bases, scrap, spawns) is edited by hand; this
script only replaces the landforms, point-symmetric so both sides are equal.
Steep forms are walls (see Heightfield.CLIFF_SLOPE), gentle ones are drivable.
Edit the lists and run:  python3 tools/gen_map_01.py
"""
import re

PATH = "world/map_01.tscn"
FORMS = {"hill": 0, "ridge": 1, "mesa": 2, "crater": 3, "ramp": 4}

# Blue's side: (name, form, position, radius, height, extra). Mirrored for Red.
PAIRS = [
    # Walls (too steep) and climbs (slow): height about the radius, or half it.
    ("RidgeNorth", "ridge", (-1150, -600), 140, 170, dict(to=(0, 360))),
    ("RidgeSouth", "ridge", (-1150, 510), 140, 200, dict(to=(0, 220))),
    ("RidgeMid", "ridge", (-520, -150), 140, 65, dict(to=(140, 0))),
    ("Massif", "hill", (-850, 150), 250, 300, {}),
    ("Boulder", "hill", (-600, 850), 190, 85, {}),
    ("Rim", "ridge", (-1850, -1230), 180, 215, dict(to=(950, 0))),
    # A plateau to hold, with a ramp at either end.
    ("Overlook", "mesa", (-450, -480), 220, 72, dict(flank=0.3)),
    ("OverlookRampW", "ramp", (-570, -480), 110, 72, dict(to=(-230, 0))),
    ("OverlookRampE", "ramp", (-330, -480), 110, 72, dict(to=(230, 0))),
    # Rolling ground, all drivable.
    ("BaseRise", "hill", (-1650, -480), 340, 55, {}),
    ("Swell", "hill", (-650, 520), 300, 45, {}),
    ("Hollow", "crater", (-1420, 400), 170, 28, {}),
]
CENTRE = [
    ("LakeBed", "crater", (0, 0), 360, 40, {}),
    ("BarNorth", "ridge", (-140, -700), 120, 150, dict(to=(280, 0))),
    ("BarSouth", "ridge", (-140, 700), 120, 150, dict(to=(280, 0))),
]


def node(name, form, pos, radius, height, extra):
    lines = ['[node name="%s" type="Node2D" parent="Heights"]' % name,
             "position = Vector2(%g, %g)" % pos, 'script = ExtResource("30_height")',
             "form = %d" % FORMS[form], "radius = %g" % radius, "height = %g" % height]
    if "to" in extra:
        lines.append("to = Vector2(%g, %g)" % extra["to"])
    if "flank" in extra:
        lines.append("flank = %g" % extra["flank"])
    return "\n".join(lines) + "\n"


def mirrored(name, form, pos, radius, height, extra):
    extra = dict(extra)
    if "to" in extra:
        extra["to"] = (-extra["to"][0], -extra["to"][1])
    # A centre ridge mirrors onto itself; pairs get the Red copy.
    return (name + "Red", form, (-pos[0], -pos[1]), radius, height, extra)


def main():
    blocks = re.split(r"\n(?=\[)", open(PATH).read())
    kept = []
    for block in blocks:
        # Old landforms, rock walls, mountain and high-ground zones go.
        if (re.search(r'parent="(Heights|Nav/Obstacles)"|name="(Heights|Obstacles|Mountains\w*|HighGround\w*)"', block)
                or re.search(r'path="res://(world/terrain/height_feature\.gd|data/terrain/(high_ground|mountains)\.tres)"', block)):
            continue
        kept.append(block.rstrip() + "\n")
    text = "\n".join(kept)
    forms = []
    for item in PAIRS:
        forms += [node(*item), node(*mirrored(*item))]
    forms += [node(*item) for item in CENTRE]
    root = '[node name="Map01"'
    text = text.replace(root, '[ext_resource type="Script" path="res://world/terrain/height_feature.gd" id="30_height"]\n\n' + root, 1)
    heights = '[node name="Heights" type="Node2D" parent="."]\n\n' + "\n".join(forms)
    marker = '[node name="Terrain" type="Node2D" parent="."]'
    text = text.replace(marker, heights + "\n" + marker, 1)
    open(PATH, "w").write(text)
    print(PATH, "relief written")


if __name__ == "__main__":
    main()
