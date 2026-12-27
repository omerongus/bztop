---
name: graphics
description: Design and generate all graphics for BZTOP (formerly SCRAPFRONT), the Godot hovertank action-RTS (repo bztop), in its locked pixel art style. Use it whenever the task touches how the game looks - new or changed units, ships, tanks, turrets, buildings, scrap, rocks, wrecks, sprite sheets, icons, effects, first-person models, unit cards, the scanner or target camera look, screen shaders - even if the user only says "add a new unit" or "the tank looks off" without mentioning art.
---

# BZTOP graphics

Everything is drawn by code from part lists: polygons with a height and a material. One list gives the top-down sprite in every heading, both team colours, the scanner look, the smooth camera render and the first-person model. So change the part list, never the PNGs.

## Read first

| When | Read |
|---|---|
| Always | `references/style.md` |
| Any ship or unit | `references/ship-rules.md` |
| Any building | `references/building-rules.md` |
| Effects, damage or icons | `references/effects-and-icons.md` |
| Putting files into the game | `references/godot.md` |

To see what good looks like, open the images in `assets/reference/`.

## Tool

```bash
pip install numpy scipy pillow "shapely>=2.1"
python scripts/sf.py list
python scripts/sf.py card heavy -o heavy.png        # close-up, game size, outline
python scripts/sf.py sheet scout light heavy        # side by side
python scripts/sf.py battle                         # a fight
python scripts/sf.py base                           # a base with every building
python scripts/sf.py demo                           # animated fight with the effects
python scripts/sf.py icon_sheet                     # HUD icons in every state
python scripts/sf.py check heavy                    # measure against the rules
python scripts/sf.py export heavy -o assets/sprites # sheets + JSON (no keys: everything)
python scripts/sf.py effects -o assets/effects      # animated effect sheets
python scripts/sf.py icons -o assets/icons          # order and unit icons
python scripts/sf.py model heavy -o assets/models   # OBJ + MTL
python scripts/sf.py camera heavy --team red        # smooth render
```

## Adding or changing something

1. Say in one sentence how its shape shows its job. If you can't, fix the idea first.
2. Write it in `scripts/sfgfx/units.py` (or `buildings.py`, `props.py`) as a function returning a `Sprite`, and add it to the dictionary at the end of the file. Build from `kit.py`, because the shared parts are what make it one army. Copy the closest existing unit as a starting point. `minelayer_hull` and `power_plant` are worked examples, not part of the game.
3. Run `card` and look at the picture. Judge the game-size view first, because that's what players see. A lovely close-up that turns to mush at game size has failed.
4. Run `check`. The limits came from the existing designs, so treat a near miss as a question. Your eyes decide.
5. Run `sheet` with its closest relatives. They should be easy to tell apart in a second.
6. Show the owner the card before exporting. He reviews pictures and decides; expect a few rounds.
7. Once he approves, run `export`. (`model` is unused while the first-person view is shelved.)

## Writing parts

- +X is forward, +Y is the right-hand side, units are game px. Later parts cover earlier ones.
- `s.add(shape, z, material, bevel)`. Typical heights: skirts 8, hull 11, turret 20. A bevel of about 1.6 or more looks rounded, less looks like cut plate.
- Materials: `team hull steel dark rust hazard deck concrete tarp bone scrap scrap2 char pit`. Lights: `tlight` and `tcoil` (team, bright and deep), `eye` (green), `white`, `amber`, `heat`, `molten`, `ember`.
- Anything that must read in the game is at least 4 game px wide.
- Turrets: ring at 0,0, gun on the centre line. The body can be lopsided.

## Not settled yet

- Final in-game sizes are set during implementation, but the Foundry stays a little bigger than the Factory.
- Nothing has been run inside Godot yet. Start with one unit and one shader, and compare with `assets/reference/`.
