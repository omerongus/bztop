---
title: Selecting units while away - five drafts from scratch
date: 2026-12-28
status: active
tags: [hud, art, selection]
related: [ui/hud/selection_panel.gd, ui/minimap.gd, .claude/skills/graphics/scripts/screens.toml, kb/howto/game-screens.md]
---

- Goal (owner): make it easier to select units that are far from the tank.
- What is wrong now: the panel says what you have (types and counts), not where
  it is or what it does. Two groups of Light Tanks cannot be told apart, except
  with a box on a 180 px map with 2 px dots, or groups made by hand.
- Drafts in `build/drafts/sq-*` (this machine only), all on the screen `away`:
  - `sq-cards`: one card per squad (units within 260 px of another), F1-F8.
  - `sq-map`: hold a key, the TACMAP opens large with unit icons.
  - `sq-flags`: no panel; a flag per squad at the screen edge.
  - `sq-roster`: a row per unit; drag down the rows.
  - `sq-feeds`: live pictures of up to four squads.
- Verified: they draw in the real game without errors. Not verified: clicks,
  frame rate (the feeds draw the map up to four more times), many squads.
- Hypothesis: squads that join and split will make card numbers jump.
- Owner: likes the cards, the roll call and the command map. Continue with them.
- Second round, `sq-command` (screens `away` and `away_map`): one system. Cards
  always; the roll call by squad beside the large map; the same F numbers on
  cards, rows and map. A squad keeps the number most of its units had.
- Verified with simulated input: click and Shift+click a card, click a row,
  drag down the rows, F2, box on the large map, numbers kept when two squads
  join. Not verified: a match played by hand, more than 6 squads (the cards
  show 6), big armies, online guests.
- Decided by the owner: a selected card unfolds its units while driving;
  Ctrl+F1-F8 makes the selection a fixed squad with that number, which stays one
  card when it spreads out. The rest is grouped by the game. Fixed squads are
  not in the draft yet.
- Owner: keep the order hints. In the draft, a thin line under the cards: keys
  to select while nothing is selected, order keys otherwise. Always there, so
  the cards do not move under the mouse. The pause menu already has the full
  list (Controls); its line on control groups must change with F1-F8.
- Built: kb/decisions/2026-12-28-squads.md. The drafts are deleted.
