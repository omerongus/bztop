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
$W --notes brute                                  # open notes from the owner: read them first
$W brute --shot a.png                             # last commit against the working files
$W brute --shot a.png --set 'skull width=12'      # try a value; no file changes
$W brute --shot a.png --sweep 'team sac=4,6,8'    # compare values in one picture
$W brute --shot a.png --film                      # a glow that breathes: four moments of it
$W brute --at 25,-4                               # which source lines draw that spot
$W brute --set 'skull width=12' --save            # write the value into the part list
```

Options for `--shot`: `--before COMMIT`, `--lineup` (next to its relatives), `--ground terrain_swamp`, `--damage hurt`, `--team red`, `--heading 90`.

The loop: shot, look at the game-size half first, find the wrong spot on the rulers (they are part-list coordinates), `--at` to find its code, edit, shot again. Write pictures to your scratch folder, not the repo.

**Knobs**: write a number as `knob('brute/skull length', 30, 15, 45)` (name, value, min, max) to use it with `--set` and `--sweep`. Outside the workbench it is just the number. Turn it back into a plain number once it is settled.

**Talking with the owner in pictures.** Start the page in the background (`$W brute --no-browser`, http://127.0.0.1:8017) and give the owner the link. When a choice is a matter of taste, ask with pictures instead of describing options:

```bash
$W brute --ask 'Which skull?' --sweep 'skull width=6,9,12' --wait
$W brute --ask 'Which draft?' --picture claws.png --picture jaws.png --wait   # different designs, from --shot
```

`--wait` ends when the owner clicks a picture or leaves a note, and prints it: run it in the background and you are told when there is an answer. The owner often sends more right after, so start it again while you work. Nothing gets lost in between: **every agent command prints, at its end, the notes and answers no command has printed yet** (kept in `.workbench/read.json`), so read the whole output. The page shows the owner which notes were read. Answer a note with `$W brute --reply 2 'Built, see question 3'`; it appears under the note.

Units whose glow breathes (material `glowhide`) move on the page and in `--ask` pictures. The owner can also draw on the unit, mark a spot, attach slider values or paste a reference picture. `--notes` lists all of that with the picture files: **open them**, the drawing says more than the text. Notes live in `docs/design/art-notes/`, so commit them; questions (`.workbench/`) are not kept in git, so record a decision that matters in `docs/design/factions.md`. The owner ticks notes off.

How it fits together: `Library` is the part lists of one version, `Studio` draws and remembers baked sprites with the same `Scene` as `sf.py`, `report` is the drawing commands, `ask` and `wait` the questions, `Handler` and `workbench.html` are the page. Tests: `tests/test_workbench.py`.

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
- Nothing has been run inside Godot yet. Start with one unit and one shader, and compare with `assets/reference/`.
