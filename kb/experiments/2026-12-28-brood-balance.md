---
title: Brood against Core Guard with mixed armies: cause and three candidates
date: 2026-12-28
status: active
tags: [balance, factions, brood]
related: [runs/20261228-0142-brood-balance, kb/howto/balance-tool.md, .claude/skills/balance/factions.toml, TODO.md]
---

# Goal (owner, 2026-12-28)
- At equal scrap, mixed armies of both factions about even. Single match-ups
  may be lopsided.

# Setup
- `balance.py mix brood core_guard`: 3 mixes of each faction, 800 scrap a side,
  open flat ground, AI against AI, 12 rounds each (candidates) or 6 (sweeps).
  Score of the Brood: -1 wiped out, +1 untouched.

# Now: -0.64 ± 0.01
- **Cause: they die on the way.** 24 Skitters against 10 Light Tanks land 14
  bites in all (140 damage) and are dead after 5 s. Tanks open fire at 900 px.
- So more damage alone does little: x2 -0.54, x3 -0.48, x5 -0.37.
- Health does: x2 -0.38, x3 -0.10. Price too: x0.6 -0.39, x0.4 +0.01.
- Speed x1.3 alone -0.55. Spit range x2: no effect (-0.63).
- Melee units stop closing in at 90 px and circle, with a bite of 95 px.
  Closing in fully (`brood_melee.preferred_distance=-30`): -0.63, no real effect.

# Candidates (exact numbers in result.json)
| | What changes | Mean | Range over the 9 fights |
|---|---|---|---|
| Numbers | cost x0.4: 8, 16, 36 | +0.02 ± 0.01 | -0.18 to +0.24 |
| Blitz | speed x1.5, damage x3, health x1.5 | +0.06 ± 0.02 | -0.21 to +0.37 |
| Blend | cost x0.6, speed x1.2, health x1.3, damage x1.5 | +0.05 ± 0.01 | -0.17 to +0.31 |

- Left out: health x3 with damage x1.3 (+0.01). Works, but the owner wants the
  Brood slim, not bulky.

# Effect where the Brood is already played
Waves of 5 Skitters, 2 Stalkers and 1 Brute, times k, against 4 Light Tanks, 3
Sentries and 1 Heavy Tank. Share of that defence left, k = 1, 2, 3:
| Now | Numbers | Blitz | Blend |
|---|---|---|---|
| .79 .56 .39 | .76 .62 .32 | .51 .00 .00 | .71 .38 .04 |

- **Numbers**: each unit fights as now, so the missions stay as hard. Endless
  buys waves by cost: it needs `wave_scale` 0.4 to send the same waves. Wrecks
  leave 40 % of the scrap; in endless `brood_salvage` 1.0 gives back the same.
- **Blend**: a unit is worth about 1.5 of now. Endless: `wave_scale` about 0.4.
  Missions need about a third fewer Brood.
- **Blitz**: worth more than 2 of now. Missions need fewer than half.
- A Brood army of 800 scrap has 14 to 32 units now, 33 to 80 with Numbers, 22
  to 53 with Blend. Hypothesis: Numbers makes big fights too slow, as fights of
  70 to 85 units already miss 60 fps (2026-12-27-performance.md).

# Limits
- Flat open ground, which is the worst place for melee: real maps have cover.
- AI against AI. A person controls range and focus better, which favours tanks.
- Not played by a person. No number of the game changed yet.

# Next
- The owner chooses (question on the studio's page). Then `balance.py apply`, the
  endless and mission numbers above, and a playtest of each mission.
