---
title: Splash on direct rocket hits, so Rocket Tanks answer the Brood
date: 2026-12-28
status: active
tags: [balance, weapons, brood]
related: [runs/20261228-rocket-splash, weapons/projectile.gd, kb/experiments/2026-12-28-brood-balance.md]
---

# Why
- Since Blend, Rocket Tanks lose to every Brood unit at equal scrap. They also
  missed their goal against Heavy Tanks (0.2). Splash was the owner's idea.

# How
- `WeaponData.splash_radius` now works for direct shots too: what stands around
  the target takes the damage, falling to half at the edge; the target takes
  only the direct hit. Armour multiplier included; no friendly fire. 0 = none,
  the value of every direct weapon but rockets.

# Results: score of the Rocket Tank, equal scrap, 6 rounds each
| Splash px | Brute | Skitter | Stalker | Heavy Tank | Light Tank | Brood mix |
|---|---|---|---|---|---|---|
| 0 (before) | -0.41 | -0.52 | -0.40 | -0.15 | -0.57 | +0.06 |
| 40 | -0.13 | -0.40 | -0.35 | +0.01 | -0.51 | +0.06 |
| 60 | +0.10 | -0.28 | -0.23 | +0.19 | -0.43 | +0.05 |
| 80 | +0.24 | -0.17 | -0.22 | +0.33 | -0.39 | +0.05 |
| 110 | +0.39 | -0.01 | -0.04 | +0.24 | -0.29 | +0.03 |

- 20 rounds: 60 px gives +0.03 ± 0.06 (Brute), +0.18 ± 0.05 (Heavy Tank);
  80 px gives +0.28 ± 0.06 and +0.25 ± 0.05.
- For comparison: mortar 55 px, mine 60 px, artillery 75 px.

# Limits
- Armies start in lines, close together, which favours splash. A lone Brute
  takes no more damage than before.

# Choice: 60 px (owner, 2026-12-28), applied to rockets.tres
- Table against every unit: runs/20261228-1006-balance-rocket-splash.
- The goal against Heavy Tanks (0.2) is missed by a hair: +0.19 with 6 rounds,
  +0.18 ± 0.05 with 20. The goal was not changed.
- Checked: 286 of 286 game tests; a fight of 6 Rocket Tanks against 9 Brutes on
  The Crossing runs without errors.
