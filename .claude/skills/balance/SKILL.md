---
name: balance
description: Measure and tune the balance between units, weapons and factions of BZTOP with automatic battles in the real game. Use it whenever a task touches unit or weapon numbers (cost, health, speed, damage, range), a new unit or faction needs its numbers, a unit feels too strong or too weak, or somebody asks who beats whom - even if they only say "the Brute is useless".
---

# BZTOP balance

Measure before changing a number. Fights run in the real game, AI against AI, so they include range, speed, aim, splash and armour, which no formula on paper does.

## Tool

`python3 .claude/skills/balance/scripts/balance.py --help` shows every command with examples. It needs only Python and Godot.

| Question | Command |
|---|---|
| What are the numbers? | `units` |
| Who wins, by how much? | `duel brute light_tank` |
| How much scrap does it take to hold them? | `price skitter heavy_tank` |
| The whole picture | `matrix` (80 s), `matrix --between brood core_guard` |
| What would a change do? | `--set brute.max_health=300 scythes.damage=60` on any of them |
| Does it still hold what the owner decided? | `goals` |

- **Score**: -1 (a is wiped out, b untouched) to +1. Both sides get the same scrap, or as near as whole units allow. `±` is the standard error; `~` marks a score that may be only chance. Use `--seeds 20` before you conclude anything from a score below 0.2.
- The same seed always gives the same fight, so any difference comes from your change.
- `--set` never touches a file. Keys are the file names in `data/units/`, `weapons/data/` and `data/ai/`.

## The loop

1. `matrix --save before`.
2. Find the cause, not only the score: who deals the damage, how long the fight lasts, how many are left. Watch the replay on the page.
3. Try one idea at a time with `--set`.
4. Let the owner choose. In the studio, `ask` runs the fight for every option, and the owner can watch each one:
   `ask "Which Brute?" --fight brute light_tank --option "As now" --option "Tougher: brute.max_health=400"`
5. After the owner's choice: `apply brute.max_health=400` (a new cost also goes to the build menu), `matrix --against last`, `goals`, `tools/run_tests.sh`.
6. Record the numbers and the reason in `kb/experiments/`, and add what the owner decided to `[[goal]]` in `factions.toml`.

Do not change numbers in `data/` without the owner's choice.

## In the studio

The Balance module shows the tables, runs fights and plays them. To point the owner at a fight, use `show` in `show_owner` or `ask_owner`: `{"a": "5 brute", "b": "light_tank", "changes": {"brute.max_health": 400}}`. The answer to `balance.py ask` arrives as a message; from a terminal add `--wait`.

## Add a faction

Add a section to `factions.toml` with its unit keys. A unit needs its `data/buildables/KEY.tres`. Then `units`, `matrix --between new_faction core_guard`.

Core Guard is the balanced baseline: tune the new faction to it, not the other way round.

## What it does not measure

- Open flat ground, both sides in lines: no cover, chokepoints, hills or buildings.
- AI on both sides. A person aims, dodges and retreats better.
- No economy, build time, repairs, sight or siege value. Artillery and Scout are worth more than their score.
- The campaign's Brood pay no scrap: check the wave sizes there after a change.

Tests: `uv run --with pytest pytest .claude/skills/balance/tests` (30 s).
