---
title: The first-person and cockpit view is removed from the game
date: 2026-12-27
status: active
tags: [view, first-person, performance, gameplay]
related: [branch:first-person-view, view/world_view.gd, tutorial/missions/mission_04_pilot.tres, kb/decisions/2026-12-27-web-input-grab.md]
---

# Decision (project owner)
- Remove it now, maybe rework it in a future release. Reasons given: bad
  performance, it does not look good, and it kills the flow of the game.
  Performance was not measured for this decision.

# What went
- `view/first_person/`, the OBJ models (`assets/gfx/models/`, 16 MB with
  import files), Field Glass, the Y key (`view_toggle`), the tutorial step of
  mission 4, the panning `AudioListener2D`, `docs/media/cockpit.gif`.
- `FirstPersonView.SCALE` is now `WorldView.METRES_PER_PX` (0.1 m per px).

# What stays
- Getting out, on foot, sniping and stealing vehicles, all top-down (the view
  zooms in on foot). `Cockpit` is the crew component, not the view.
- The graphics skill can still write the models (`sf.py model`).

# To bring it back
- Branch `first-person-view` is the last commit that has it (Godot 4.8).
- `WorldView.effect()` and `WorldView.mouse_on_ground()` were its hooks.
- The web input grab must learn it: Godot captures the canvas, while the grab
  locks the page (see the related decision).
