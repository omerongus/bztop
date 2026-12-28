---
title: Owner calls settled while doing sections 1-5 of TODO.md
date: 2026-12-27
status: active
tags: [design, endless, co-op, balance, settings]
related: [TODO.md, 53983f7, c3e2f8c, 9821ca5, b5dca1c, docs/design/endless.md]
---

The owner asked for sections 1-5 to be done without them, "(owner)" items
included. Each choice below is easy to change.

- **Game speed**: a slider per kind of match (50-150%), not one for all.
  Default 75% for skirmish, campaign and tutorial, 100% for endless. Online is
  always 100%, so both games agree (`core/game_speed.gd`).
- **2.4 Command key on Firefox/Safari**: no second fixed key. Command mode is
  rebindable like the rest (Settings > Keys).
- **4.1 Staying past the quota**: a better pick. Each wave past the quota
  counts double toward the next one, which offers 4 cards. Rejected: a scrap
  cache (income from nothing, against scarcity) and a score multiplier (does
  not help the run).
- **4.2 Upgrades**: Dug In (defences fire 40% faster, units 10% slower), Back
  Stab (rear hits +50%), Shaped Charges (+35% against armour), Minefield (mines
  half price, twice as many). None gives scrap. Dropped: Harvesters carry +5.
- **4.4 Co-op picks**: players alternate. After 20 s either may pick, so an
  absent partner blocks nothing. Rejected: a veto (another step mid-fight).
- **4.5 Sector modifiers**: Night, Rich Vein, Nest, Silence, one per sector
  from the second; a run sees all four before one repeats. Every 5th wave is
  special (swarm, hunters after Harvesters, spearhead), 20% bigger. Storms and
  swamp left out.
- **5.1 Free respawn**: a tank that respawns free leaves no scrap, in every
  mode. Its cargo still drops.
- **5.3 Directional damage**: front/rear multipliers in `UnitStats`. Brute
  0.65 front, 1.75 rear, health 320 -> 260; Stalker and Gorger 1.5 rear.
