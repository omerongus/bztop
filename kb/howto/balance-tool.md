---
title: Measure and tune balance with the balance skill
date: 2026-12-28
status: active
tags: [balance, tools, factions]
related: [.claude/skills/balance/SKILL.md, runs/20261228-0007-balance-first-table, kb/decisions/2026-12-28-balance-tool.md]
---

- How to use it: `.claude/skills/balance/SKILL.md`. Page: the Balance
  module of the studio (howto/studio.md).
- The game runs from a copy in `~/.cache/bztop-balance/` (not in `~/docs`,
  which Syncthing copies), refreshed before each run.
- Timings (Ryzen 4650U, 10 processes): full table of 45 pairs x 6 rounds 80 s,
  one duel 5 s, price 30 s.

# What made fights unreliable (each verified)
- Same seed, different fight: sounds and effects draw from the same random
  numbers as shots, at the pace of the real clock. The arena removes them; 12 of
  12 repeats are then identical, and runs take about half the time.
- Without a navigation mesh, `reachable_point()` sends every move order to the
  middle of the map. The arena has a one-rectangle mesh.
- A resource changed in memory is loaded from disk again when nobody holds it:
  tried numbers had no effect. `arena.gd` keeps them in `_tuned`.
- "360 scrap each", rounded per side, differs by up to 20 % (2 Assault Tanks of
  150 against 3 of 130). `even_counts()` keeps it within 5 %.
