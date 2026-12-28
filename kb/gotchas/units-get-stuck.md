---
title: Harvesters (and other units) stop for ever
date: 2026-12-28
status: active
tags: [ai, economy, movement]
related: [economy/scrap_pickup.gd, controllers/unit_ai_controller.gd, ai/states/harvester/seek_state.gd, tests/test_unit_ai.gd, "issue #79"]
---

- Symptom: a Harvester stands on a piece of scrap, or pushes against nothing
  visible. Shooting it frees it.

# Cause 1: on the piece, without picking it up
- `body_entered` fires once. If the cargo had no room then and was unloaded on
  the spot (a piece within 110 px of the Foundry), nobody asked again.
- Fix: the piece remembers who stands on it and tries while they do.

# Cause 2: head-on against a parked ally
- Units are not on the navigation mesh. The way led straight through an idle
  Sentry, and separation only pushed back along the same line.
- Fix: `navigate_to()` goes sideways when a unit under way moves less than
  20 px in 1.5 s; the other side and longer each time.

# Also
- A Harvester that gets no nearer to a piece in 8 s leaves it alone for 30 s.

# How it was measured
- Whole AI matches on map_02 (tool `matches.py`, branch studio-team, with a
  debug probe), stuck = within 25 px for 40 s with work to do.
- Seeds 7 to 11, 10 min each: 8 cases in 4 of 5 matches before, 0 after. Seeds 2 to 6,
  7 min: 3 before, 0 after.
