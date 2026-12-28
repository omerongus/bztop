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
- Ask the owner with pictures: `--ask 'Which?' --sweep ...`. The page is the
  Art module of the studio (howto/studio.md): drag to draw, click to mark.
- Tests: the command at the top of `tests/test_workbench.py` (about 75 s).

# Notes and answers
- In the studio, with those of the other agents. Notes from before 2026-12-28:
  `docs/design/art-notes/`. `--film` shows the glow through a breath in one
  still picture.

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
