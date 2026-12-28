---
name: levels
description: Design and check the maps of BZTOP - skirmish maps, campaign missions, terrain, scrap, bases, routes and chokepoints. Use it for a new map, a change of a map, or when a map feels unfair, empty or cramped - even if they only say "the middle is boring".
---

# BZTOP levels

```bash
L="uv run -q --with pillow python .claude/skills/levels/scripts/maps.py"
$L list
$L check map_01 --picture build/map.png    # numbers, warnings, a picture from above
$L check map_01 --before HEAD              # and what changed
```

Look at the picture and at the real thing (`screens.py`, skill `graphics`; `playtest.py play skirmish:map_01 --camera map`).

## How maps are made

- Skirmish maps are written by scripts: `tools/gen_map_01.py` (only the relief) and `tools/gen_map_02.py` (all of it). Change the lists there and run it; edits in the scene are lost.
- One side is written, the other is its mirror image through the middle.
- Campaign maps: `tools/gen_campaign_maps.py`. Endless sectors are generated while playing (`endless/sector_builder.gd`).
- Ground (rubble, swamp, lake) and forms (hill, ridge, mesa, crater, ramp): `docs/DEVELOPMENT.md`, Terrain. Steep ground is a wall. High ground shoots farther and sees more.
- A new skirmish map also goes into `world/map_catalog.gd`, and needs `Spawns/RedPlayerSpawn` for online play.

## A good map

- **Fair**: no warnings about the two sides. The map tool compares scrap, ways and ground.
- **Choices**: at least two ways to the enemy, different in length, cover or speed. Three tanks side by side need 200 px; the tool warns only if even the widest way is narrower.
- **Reasons to leave home**: the scrap near a base lasts a few minutes; most of it lies between the bases. Scrap is finite, so it also sets how long a match lasts.
- **Places with a name**: a hill worth holding, a lake to shoot across. Say in one sentence what a player will tell about this map.
- **Rhythm**: about 15 s from base to base is small, 25 s is large.

## The loop

1. Say in a sentence what the map is for. Draw the plan as a table of forms and places, and ask the owner before details.
2. Build it, `check`, look at the picture.
3. `matches.py run --map NAME --seeds 10` (skill `analysis`): length, scrap left over, units that get stuck, wins of each side.
4. Show the owner the map, and ask them to drive on it: feel and sight lines cannot be measured.

## In the studio

The Maps module draws every map; the owner clicks a place and you get its coordinates. To show one use `show`: `{"map": "map_01", "x": -450, "y": -480}`.

Tests: `uv run --with pytest --with pillow pytest .claude/skills/levels/tests`.
