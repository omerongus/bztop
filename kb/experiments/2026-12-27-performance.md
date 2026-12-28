---
title: Performance in a late endless wave and a big skirmish
date: 2026-12-27
status: active
tags: [performance, fog, navigation, web]
related: [runs/20261227-2300-balance-and-performance, 54b3507, systems/fog_grid.gd, world/nav_region.gd]
---

# Setup
- Headless Godot 4.8 (CPU only, no drawing), `--fixed-fps 60`. Endless: wave
  25, 53 units. Skirmish: 40 v 40 on map_02, 85 units. Old and new version in
  turns, laptop on battery. Scripts: `runs/20261227-2300-balance-and-performance`.

# Results (frame time, ms)
| Scene | Mean before | Mean after | p95 before | p95 after |
|---|---|---|---|---|
| Endless | 22.5 | 16.8 | 50.7 | 29.7 |
| Skirmish | 34.4 | 24.6 | 95.8 | 29.8 |

- Endless in Chromium, new version, drawing off: mean 38.7, p95 136, worst 310.

# What was slow, and the fix
- Fog: a whole team's sight in one frame. Now spread over the interval, and
  the view from a cell is remembered.
- `separation()`: every unit listed all units every frame. Now their
  positions are gathered once per frame.
- Tacmap drawn every frame (now every 0.06 s) and the ground under each unit
  looked up every frame (now every 3).
- A freeze each time a building went up: the route grid looked up the ground
  again. Costs are now remembered: 580 -> 125 ms on map_02, 148 -> 30 on map_01,
  same routes.

# Limits and next
- Never measured on a real GPU, so drawing cost is unknown.
- 60 fps needs 16.7 ms: big fights are still over it, on the web clearly.
- Next: the unit AI (about 6 ms per frame at 70 units), then the first sight
  pass of a match (about 250 ms, once) and the rest of the route grid.

# Gotcha
- `~/docs` is a Syncthing folder: large builds in `build/` get indexed and
  sent, which also disturbs timings. Put throwaway copies in `~/.cache`.
- Timings change up to 3x with clock speed: always run old and new in turns.
