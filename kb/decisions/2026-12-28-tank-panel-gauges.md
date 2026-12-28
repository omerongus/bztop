---
title: Tank panel - hull as a stack of armour plates, like the ammo
date: 2026-12-28
status: active
tags: [hud, art]
related: [TODO.md (2.6), ui/hud/gauge_stack.gd, ui/hud/hull_stack.gd, ui/hud/tank_panel.gd]
---

- Owner's choices, from pictures: armour plates (over a tank seen from above
  and a shield); hull points kept as a number, in the header
  (`HudHeader.note`, in place of the ticks).
- Made without asking: hull on the left and ammo on the right, so both amber
  at once are not confused; plates keep the old colours (amber under 50 %,
  red and blinking under 25 %).
- What made the panel wide was the info line, not the bar. It is now two lines
  (ground and altitude; mines and cockpit key). Panel at 1280x720 and UI scale
  0.85: about 332 -> 213 px wide, 76 -> 80 px high.
- `PANEL_WIDTH` 226 fits "CANNON READY · MG READY", so the panel does not
  change size at each reload. "DISGUISED" and "NO AMMO" still widen it.
- Low hull or ammo replaces the mines line with a warning.
- Fixed on the way: "respawn in N s" was written to a hidden label.
- `ui/hud/hull_schematic.gd` was already unused; left in place.
- Verified: 285 of 285 tests; pictures of the real panel at four levels, on
  foot, harvester, cargo, disguised, destroyed; a battle clip. Not played by
  hand.
