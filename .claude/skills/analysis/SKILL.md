---
name: analysis
description: Evaluate how BZTOP plays as a whole - length and pace of matches, who leads and whether it can turn, what is built or never built, dull stretches, scrap, units that get stuck - by playing many matches AI against AI. Use it before and after a change of rules, economy, AI or maps, or when somebody asks whether the game is fun, fair, too long or too slow - even if they only say "matches feel dead after five minutes".
---

# BZTOP analysis

You say what happens and why. What to do about it is a proposal for the owner; the skill `gameplay` says how to write one.

```bash
M="python3 .claude/skills/analysis/scripts/matches.py"
$M run                                   # 8 matches on every map, 1 to 2 min
$M run --set harvester.max_speed=150 --against last
$M match last 3                          # one match, minute by minute
```

## The loop

1. **Question first.** "Is it fun" cannot be measured. "Does the side that is behind after half the match ever win" can.
2. Measure how it is now, and keep the run: `--save NAME`.
3. Look at single matches, not only at the medians: the extremes tell the story. Then watch one: `playtest.py play skirmish:map_02 --from SECONDS --seed N` (skill `playtest`; close to, but not exactly, the same match).
4. Find the cause in the code or the numbers. Test it: change one thing with `--set`, compare with `--against`.
5. Write to `kb/experiments/`: question, command, numbers, conclusion, what you do not know.

## Reading the numbers

- 8 matches show big effects only. "Blue won 6 of 8" is chance. For less than a doubling use `--seeds 20` or more.
- **decided at** near 0 % with no comebacks: the start decides, the rest is waiting. **lead changes** 0: one side only grows.
- **quiet share**: time in which nothing is lost. Some calm is needed to build; long calm after the first fights is dull.
- **scrap left on map** high while banks are empty: harvesters are not doing their work.
- **Never built**: too expensive, too late, or the AI does not know it. Check `ai/commander/` before you blame the unit.
- **Stood still with work to do** is nearly always a bug. Give it to the Engineer with place, second and seed.

## What it does not tell

- Both sides are the same AI. A person builds other things, dodges, and drives a tank. Never call a match "fun" from these numbers.
- The Brood, the campaign, endless and online are not in it: `balance` for fights against the Brood, `playtest` for waves.
- A match ends undecided after 30 minutes (`--minutes`).

## In the studio

The Matches module shows the runs and the army value of every match. To point the owner at one use `show`: `{"run": "20261228-1500-matches-run", "match": 3}`.

Tests: `uv run --with pytest pytest .claude/skills/analysis/tests` (40 s).
