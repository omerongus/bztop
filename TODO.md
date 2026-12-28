# TODO

Written on 2026-12-27, on v0.1.5. Sections 1-5 are done except where a box is
open; choices in `kb/decisions/2026-12-27-todo-owner-calls.md`.

- **Size**: S = one short session, M = a few sessions, L = a project of its own.
- **Source**: where the item comes from. *New* = proposed now, not asked before.
- **(owner)** = needs a decision from you before any code.

## 1. Check first (v0.1.5 leftovers)

- [ ] **1.1** Play the web build in a normal desktop browser: fullscreen,
  Alt+Tab, two monitors. Only tested on a virtual display. S. *kb/log.md*
  **Checked on a virtual display:** fullscreen, focus loss. Left: two
  monitors and a real GPU, by hand.
- [x] **1.2** Fullscreen in Firefox: never confirmed. S. *kb/log.md*
- [x] **1.3** Online 1v1 and co-op on Godot 4.8, web and desktop. S. *kb/log.md*
- [ ] **1.4** Internet playtest between two homes. Only a STUN server is used,
  so some routers may not connect; if so, decide on a relay (TURN) server.
  M. *DEVELOPMENT.md, Next*
  **Left:** needs two homes. A relay costs money every month, so try first and
  decide only if a connection fails.

## 2. Fixes and quality

- [x] **2.1** Run the tests in CI on every pull request. Today CI only builds,
  so a broken test does not stop a release. Needs a runner script in the repo
  (a working one is in `kb/howto/run-tests.md`). S-M. *New*
- [x] **2.2** Speed up the `endless` tests: about 120 s of the 129 s of the
  whole suite when run in series. S. *kb/howto/run-tests.md*
- [x] **2.3** Measure performance (frame time, web and desktop) in a late
  endless wave and a big skirmish, before optimizing anything. M. *New*
- [x] **2.4** Command key for browsers without keyboard lock (Firefox, Safari):
  a second key besides Ctrl. Solved by 3.2 if that comes first. S. (owner)
  *kb/decisions/2026-12-27-web-input-grab.md*
- [x] **2.5** Tanks catch on wall and rock corners and look stuck. Check whether
  it still happens since the terrain rework. S. *Playtest, item 15*
- [ ] **2.6** The hud needs more improvement. A first thing to do will be to
  use the same kind of bar for the hull as the one for ammo. A vertical bar
  with something symbolic to the hull status. This will free up some horizontal
  space

## 3. Interface

- [x] **3.1** Less HUD on screen: smaller, some transparency, ammo drawn as a
  stack of bullets. Partly done (compact HUD of 2026-12-13); transparency and
  the bullets are not. M. *Issue #65*
- [x] **3.2** Key rebinding in Settings. M. *Issue #15*
- [x] **3.3** Volume sliders: sound is only ON or OFF today. S. *Issue #15*
- [x] **3.5** Direction marker when your tank is hit. The alert says "under
  fire" and a compass direction, but nothing points there on screen. S.
  *Issue #15*
- [x] **3.6** Skirmish setup screen: map, difficulty, rules and colours in one
  place before the match. M. *DEVELOPMENT.md, Next*
- [x] **3.7** End screen with stats over time and per unit type. M. *Issue #15*

## 4. Endless and co-op

- [x] **4.1** A reward for staying past the quota; leaving is always safer now.
  Options: a scrap cache, a score multiplier or a better pick. S-M. (owner)
  *endless.md*
- [x] **4.2** Upgrades that change how you play instead of flat percentages,
  plus a HUD line with the totals. M. (owner) *endless.md*
- [x] **4.3** Co-op awareness: name tag, own tacmap blip, "partner down" alert,
  ping key. M. *endless.md, PR C review*
- [x] **4.4** Co-op upgrade picks: the first click wins today. Alternate the
  pick, or allow a veto. S. (owner) *endless.md*
- [x] **4.5** Sector modifiers (night, storms, rich but swampy) and a special
  wave every 5th wave. M. *endless.md, open ideas*

## 5. Combat and balance

- [x] **5.1** Skirmish: the free respawned tank drops 50 scrap per death, so
  dying creates scrap. Endless already fixed this. S. (owner) *endless.md*
- [ ] **5.2** Balance pass over the `.tres` data, Core Guard against the Brood
  first. M. Comes before 6.2. *Issue #8*
  **Done:** a first pass on the Core Guard's own units, and directional damage
  on the Brood. **Left:** Core Guard against the Brood, where every tank wins
  at equal scrap. *kb/experiments/2026-12-27-balance-duels.md*
  **Done:** Blend, chosen by the owner: the factions are even (+0.06).
  **Left now:** play missions 1 to 4 by hand, Rocket Tanks against
  Brutes.
  *kb/experiments/2026-12-28-brood-balance.md*
- [x] **5.3** Directional damage: Brood weak points, Brute front armour. M.
  *campaign.md*
- [x] **5.4** On foot is top-down only now: review whether sniping hatches and
  stealing tanks still feel good, and tune zoom and rifle. S-M. *New*
- [x] Speed right now is too fast for the strategy (default) mode. It is great
  for a roguelike and/or deathmatch modes. Maybe we should add a slider for
  overall speed, with some sane defaults.

## 6. Content

- [x] **6.1** Final Brood art. Reviewed with the owner on the art workbench;
  still to be seen in a running match. *factions.md, kb/log.md*
- [ ] **6.4** More skirmish maps: there are two. M. *Issue #9*
- [ ] **6.5** Music: there is none. Synthesized like the effects, or licensed
  tracks. M. (owner) *New*
- [ ] **6.6** A pilot moment (bail out, steal a tank) in a campaign mission. S-M.
  *campaign.md*
- [ ] **6.7** A 67 reference. S. (owner) *Issue #63*
- [ ] **6.2** Second human faction (the Bulwark Pact): faction data, a smaller
  roster, a picker in the menus. L. Last on purpose: heavy work, and the two
  factions we have must be balanced first (5.2). *factions.md*
- [ ] **6.3** Its campaign, and later the Brood's. L, after 6.2. *factions.md*

## 7. Housekeeping

- [ ] **7.1** Close issue #75 (remove first person): done in v0.1.5. S.
- [ ] **7.2** Update or close #15, #8 and #9: most of their boxes are already
  done but not ticked. S.
- [ ] **7.3** Record what the `scratch/` probes found in kb/, then delete the
  ones not needed. S. *kb/log.md*
- [ ] **7.4** Trademark check for the name BZTOP. S. *Issue #9*

## Shelved

- First-person view: branch `first-person-view`.
- Single 3D view: branch `iter-42-single-view`.

## Suggested order

1. **1.1-1.3** and **2.1**: be sure v0.1.5 is solid and stays that way.
2. **3.1-3.5**: small changes that every player sees.
3. **4.1-4.3** or **5.1-5.2**: more depth in the modes that already exist.
4. **6.4-6.7**: more content, on top of a stable base.
5. **6.2-6.3**: the second human faction, once **5.2** is done.
