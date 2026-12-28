---
name: playtest
description: See BZTOP running - play a map, mission, endless wave or a battle between chosen armies in the real game and get a clip, pictures and a report of what happened. Use it whenever a change must be seen in the game, a bug must be reproduced, or somebody asks how something looks or feels in a match - even if they only say "does it work in game?".
---

# BZTOP playtest

`python3 .claude/skills/playtest/scripts/playtest.py --help` shows every command with examples. It needs Godot, ffmpeg and xvfb-run, and opens no window. A minute of match takes about 20 s, a second of clip about 3 s.

```bash
P="python3 .claude/skills/playtest/scripts/playtest.py"
$P situations                                    # what can be played, and the units
$P play skirmish:map_02 --from 120               # AI against AI, two minutes into it
$P play battle:map_01 --blue "6 light_tank" --red "10 skitter"
$P play endless --wave 6 --from 45               # a later wave
$P at 20261228-0047-00 1.5 .5 .4                 # what stands at a spot of the clip
```

## How to test

1. Choose the shortest situation that shows it. `battle` for a unit or weapon, `skirmish` for the AI and the economy, `endless` for waves.
2. **Open the sheet** (`sheet:` in the report). The numbers do not show an ugly or confusing picture.
3. Read the errors, then the events and the two columns of units and scrap.
4. Repeat with another `--seed` before you call something a pattern.
5. Write findings to `kb/` with the command that reproduces them.

- `--camera`: `action` follows the fight, `player` is the player's view, `map` shows everything, `spot` stays at `--spot`.
- `--script FILE.gd` adds a node of yours to the running match, to press a button, change a value or print something. Lines it prints that start with `PROBE` are in the report.
- The game runs from a copy with your uncommitted changes, and with settings of its own.

**What this cannot tell:** how the controls feel, how it sounds, real frame rates (it draws without a graphics card), two players online. Missions and tutorials only show their start, because nobody does what they ask for. Say so instead of guessing.

## In the studio

The Playtest module plays the same situations. The owner can click a spot of a clip, and you get the units there with a picture. In their own game (Play it yourself), F9 marks a moment. To show the owner a play use `show`: `{"play": "20261228-0047-00", "second": 1.5, "x": 0.5, "y": 0.4}`, or `{"situation": "endless", "options": {"wave": 6}}` to fill in the form.

Tests: `uv run --with pytest pytest .claude/skills/playtest/tests`.
