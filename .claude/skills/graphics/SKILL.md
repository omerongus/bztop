---
name: graphics
description: Design and generate all graphics for BZTOP (formerly SCRAPFRONT), the Godot hovertank action-RTS (repo bztop), in its locked pixel art style. Use it whenever the task touches how the game looks - new or changed units, ships, tanks, turrets, buildings, scrap, rocks, wrecks, sprite sheets, icons, effects, first-person models, unit cards, the scanner or target camera look, screen shaders, the HUD, menus and maps - even if the user only says "add a new unit" or "the tank looks off" without mentioning art.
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

`uv run scripts/sf.py ...` brings the Python packages with it; with plain `python`, install them first.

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

## Workbench

Use it for every change to a unit. One call gives one picture (before and now, close up and at game size) and a few numbers:

```bash
W="uv run .claude/skills/graphics/scripts/workbench.py"    # from the repo root
$W brute --shot build/shots/a.png                # last commit against the working files
$W brute --shot a.png --set 'skull width=12'      # try a value; no file changes
$W brute --shot a.png --sweep 'team sac=4,6,8'    # compare values in one picture
$W brute --shot a.png --film                      # a glow that breathes: four moments of it
$W brute --at 25,-4                               # which source lines draw that spot
$W brute --set 'skull width=12' --save            # write the value into the part list
```

Options for `--shot`: `--before COMMIT`, `--lineup` (next to its relatives), `--ground terrain_swamp`, `--damage hurt`, `--team red`, `--heading 90`.

The loop: shot, look at the game-size half first, find the wrong spot on the rulers (they are part-list coordinates), `--at` to find its code, edit, shot again. Write pictures to `build/shots/`, which git ignores.

**Knobs**: write a number as `knob('brute/skull length', 30, 15, 45)` (name, value, min, max) to use it with `--set` and `--sweep`. Outside the workbench it is just the number. Turn it back into a plain number once it is settled.

**Talking with the owner in pictures.** When a choice is a matter of taste, ask with pictures instead of describing options, one change per question:

```bash
$W brute --ask 'Which skull?' --sweep 'skull width=6,9,12'
$W brute --ask 'Which draft?' --picture claws.png --picture jaws.png   # different designs, from --shot
```

The question appears in BZTOP Studio (skill `studio`), and the answer arrives as a message. From a terminal add `--wait` in the background; `studio.py notes` lists what the owner left. A chosen value is kept with `--set ... --save`. Units whose glow breathes (material `glowhide`) move there. Record a decision that matters in `docs/design/factions.md`.

## Screens: HUD, menus, maps, fights

For everything that Godot draws itself. One call plays the real game up to a screen and gives one picture, before and now:

```bash
X="uv run .claude/skills/graphics/scripts/screens.py"      # from the repo root
$X list                                            # screens and drafts
$X hud --shot build/shots/a.png --panel TankPanel  # last commit against now, one panel enlarged
$X critical --shot build/shots/a.png --before HEAD~3
$X hud --panels                                    # panels, their size in px and the file that draws them
$X hud --at .1 .95                                 # what stands at that spot of the picture
```

**Drafts.** To compare ideas, do not copy the project and do not change the game. Put the changed files in `build/drafts/NAME/`, each at its path in the project (`build/drafts/plates/ui/hud/tank_panel.gd`), and look at them with `--now draft:plates`, or two of them with `--before draft:a --now draft:b`. Ask the owner with one option per draft: `"show": {"screen": "critical", "panel": "TankPanel", "now": "draft:plates"}`. Then write the chosen one into the project.

Check a change of the HUD in `hud`, `critical`, `selected` and `on_foot` at least. A screen that is missing goes into `scripts/screens.toml`, and how to reach it into a `state_` function of `screens.gd`.

## In the studio

In the Art module the owner sees the unit now and before, moves the knobs, marks a spot or draws on it. With the message you get the source lines under the mark and a picture with the mark in pink: the drawing says more than the text. In its half "Screens" the owner sees a screen of the game now and before; it follows the files as you save them. A mark there comes with the panel and the file that draws it. To show one: `{"screen": "hud", "panel": "TankPanel"}`, and optionally `before` and `now` (a commit or `draft:NAME`).

To show a unit use `show` in `show_owner` or `ask_owner`: `{"key": "brute", "values": {"brute/skull width": 9}}`, and `x`, `y` for a spot.

How it fits together: `Library` is the part lists of one version, `Studio` draws and remembers baked sprites with the same `Scene` as `sf.py`, `report` is the drawing commands, `marked` what the owner points at; `module/` is the page. `screens.py` takes pictures of the game with `screens.gd` in a copy of the project (`game.py` of the studio). Tests: `tests/`.

## Adding or changing something

1. Say in one sentence how its shape shows its job. If you can't, fix the idea first.
2. Write it in `scripts/sfgfx/units.py` (or `buildings.py`, `props.py`) as a function returning a `Sprite`, and add it to the dictionary at the end of the file. Build from `kit.py`, because the shared parts are what make it one army. Copy the closest existing unit as a starting point. `minelayer_hull` and `power_plant` are worked examples, not part of the game.
3. Run `workbench.py KEY --shot` (or `card` for something new) and look at the picture. Judge the game-size view first, because that's what players see. A lovely close-up that turns to mush at game size has failed.
4. Run `check`. The limits came from the existing designs, so treat a near miss as a question. Your eyes decide.
5. Run `sheet` with its closest relatives. They should be easy to tell apart in a second.
6. Show the owner the unit with `--ask` (or its card) before exporting. The owner reviews pictures and decides; expect a few rounds.
7. Once he approves, run `export`. (`model` is unused while the first-person view is shelved.)

## Writing parts

- +X is forward, +Y is the right-hand side, units are game px. Later parts cover earlier ones.
- `s.add(shape, z, material, bevel)`. Typical heights: skirts 8, hull 11, turret 20. A bevel of about 1.6 or more looks rounded, less looks like cut plate.
- Materials: `team hull steel dark rust hazard deck concrete tarp bone scrap scrap2 char pit`. Lights: `tlight` and `tcoil` (team, bright and deep), `eye` (green), `white`, `amber`, `heat`, `molten`, `ember`.
- Anything that must read in the game is at least 4 game px wide.
- Turrets: ring at 0,0, gun on the centre line. The body can be lopsided.

## Not settled yet

- Final in-game sizes are set during implementation, but the Foundry stays a little bigger than the Factory.
