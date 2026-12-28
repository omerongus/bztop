---
title: Design units with the art workbench
date: 2026-12-27
status: active
tags: [art, graphics, brood, tools]
related: [.claude/skills/graphics/scripts/workbench.py, .claude/skills/graphics/scripts/sfgfx/knobs.py, .claude/skills/graphics/tests/test_workbench.py, kb/decisions/2026-12-27-art-workbench.md]
---

# Use
- Agents: `workbench.py KEY --shot a.png` and the other one-call commands in
  `.claude/skills/graphics/SKILL.md`, Workbench. No browser or server.
- Ask the owner with pictures: `--ask 'Which?' --sweep ... --wait`, in the
  background, with the page running. Checked end to end in Chromium.
- On the page: drag to draw, click to mark a spot, paste a reference picture.
- The page: `uv run .claude/skills/graphics/scripts/workbench.py brute`
  (first time on a machine: about 60 MB of packages, no system install).
- Open notes, for an agent or on the other machine: same command with
  `--notes [KEY]`. Notes are in `docs/design/art-notes/KEY.json`; commit them.
- Tests: the command at the top of `tests/test_workbench.py` (about 65 s in one go, 32 s in four parts with `-k`).

# Notes and answers
- Any agent command prints what the owner sent since the last one, and marks it
  read in `.workbench/read.json` (per machine, not in git: on another machine
  all open notes count as unread). `--wait` ends at once if something is unread.
- `--reply N TEXT` answers note N on the page. `--film` shows the glow through a
  breath in one still picture.

# Timings (12-thread desktop, Brute, Chromium)
- `--shot`: 11 s. A sweep of three values: 15 s. `--at`: about 1 s.
- Slider to game-size picture: 1.6 s. Everything settled: about 5 s.
- First picture after starting: about 10 s for all four.

# Limits
- Hive Core and Spawning Pit are slow: a game-size Hive Core bakes in 7 s.
- Close-ups use coarser dirt noise than an export would. Game-size views use
  the exact one.
- A knob needs a literal name and number, and its name only once in the code.
- Pictures move only for units with `glowhide`: 30 pictures per breath, as an
  animated PNG. `Scene.film` mixes them from three drawings (0.4 s more than a
  still).
