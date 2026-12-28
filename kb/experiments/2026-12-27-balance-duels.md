---
title: Balance: equal-scrap duels, on-foot sniping, wall corners
date: 2026-12-27
status: active
tags: [balance, ai, on-foot, collisions]
related: [runs/20261227-2300-balance-and-performance, b5dca1c, data/units/, weapons/data/]
---

# Setup
- Duels: about 360 scrap per side, open flat arena, AI against AI, 2 seeds,
  sides swapped. Score = difference in surviving value (-1 to 1). Scripts and
  results: `runs/20261227-2300-balance-and-performance`.

# Results: mean score against the other human units
| Unit | Before | After |
|---|---|---|
| Scout | +0.04 | +0.06 |
| Light Tank | +0.25 | +0.18 |
| Rocket Tank | -0.19 | -0.15 |
| Heavy Tank | +0.05 | -0.16 |
| Assault Tank | -0.32 | +0.10 |
| Artillery | -0.46 | -0.44 |
| Sentry | +0.63 | +0.41 |

- Rocket Tank against Heavy Tank: -0.05 -> +0.49, now the counter it should be.
  **Corrected 2026-12-28:** about even, -0.03 ± 0.03 (20 rounds, 9 against 8,
  720 scrap each, same numbers). This run had 2 rounds and 400 against 360 scrap.
- Changes: Sentry cost 35 -> 40, health 170 -> 140; Assault Tank cost 150 ->
  130, health 420 -> 440; rockets x2.2 -> x2.8 against armour.
- Every human tank beats every Brood unit at equal scrap. Expected: the Brood
  pay nothing and win by numbers.

# On foot (5.4)
- Simulated sniper (0.2 s reaction, 5 px screen error) against a tank hunting
  it: 14-19 of 25 sniped in 0.8-1.0 s with 2 shots, at 250 and 400 px. Strong
  already, so the hatch stays at 4 px (5 and 6 px changed little).
- Rifle interval 0.7 -> 0.9 s, to leave the tank time to answer. Not simulated
  again after the change.
- Zoom on foot 1.6 -> 1.35: the view is 853 px wide instead of 720, and the
  rifle reaches 640 px.

# Wall corners (2.5)
- 480 drives into walls (3 maps, constant input): 258 touched one, none stuck
  over 0.5 s at a grazing angle. No longer happens. Unit against unit was off.

# Limits
- Sides were rounded to 360 scrap one by one, so they differ by up to 20 %. The
  Assault Tank fought as 2 (300 scrap) before and 3 (390) after: part of its gain
  is that. Newer table: `runs/20261228-0007-balance-first-table`.
- Two seeds, AI only, no terrain. Artillery and Scout are worth more than their
  score (indirect fire, sight), so they were not changed.
- Nobody has played these numbers yet.
