---
title: Brood team colour at game size, before and after the hide
date: 2026-12-27
status: active
tags: [art, brood, team-colour]
related: [.claude/skills/graphics/scripts/sfgfx/brood.py, .claude/skills/graphics/scripts/sfgfx/pixel.py, view/top_down/shaders/team_paint.gdshaderinc]
---

- Measured at 55fd005: share of a unit's pixels that change between blue and
  red, at game size (0.556 art px per game px), mean of 8 headings.
- Core Guard vehicles: 22-32 % (rule: 20-36 %). Skitter 6.6 %, Stalker 5.9 %,
  Gorger 2.5 %, Brute 2.2 %, Spawning Pit 0.8 % (one heading).
- Cause: only the weak-point sac and small slits are team coloured. The bone
  skull and the green wet rim dominate at game size.
- Drafts, one heading, rim included: painted hide 16-23 %, crest over the
  skull 12-17 %, team-coloured rim 15-31 %. Owner chose the crest
  (2026-12-27, on the workbench page).
- Limit for any fix: the game recolours exact marker colours, so team pixels
  must never be blended. The wet rim blends the body's edge pixels; it has to
  skip team-coloured ones.
- The owner then asked for thin lines on the skull instead of the full crest
  (docs/design/art-notes/brute.json #1). One line, or two on skulls at least
  `WIDE_SKULL` wide: two on a narrow one run together at game size.
- Built: material `hide` (team ramp, no metal chips), lines in `cranium()`,
  `back_plates()`. Same measure, after: Skitter 21 %, Stalker 19 %, Brute 16 %,
  Gorger 20 %, Spawning Pit 14 %. (With the full crest: 21, 27, 22, 27 %.)
- The rim now skips team pixels; `test_team_pixels_keep_their_exact_marker`
  guards that and a 14-36 % range.
- That measure counts every pixel that changes, also those lit by the glow.
  Exact paint markers only, share of the opaque pixels in the exported hull
  sheets (all headings): Skitter 16 %, Stalker 13 % (top 21 %), Brute 18 %,
  Gorger 17 %, Spawning Pit 13 %; Scout 25 %, light tank 18 %, heavy tank 19 %.
