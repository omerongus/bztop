# ENDLESS: the endless siege (design)

Status: PR A (solo, one generated sector) in progress, Dec 2026. PR B (move
on) and PR C (online co-op) follow.

## Decided (owner, 2026-12-12)
- **Shape: siege, then move on.** Brood waves besiege you on a sector that
  is generated from a seed. After a quota of waves an exit (Lift Point)
  opens. You can **stay**, for harder waves and more upgrade picks while the
  fields run dry, or **move on**: pack the Foundry, defend a lift-off, and
  arrive at a fresh generated sector with what you brought.
- **Enemy: the Brood only** for now. A human commander can come later.
- **Co-op: online, shared base.** It uses the WebRTC copy-paste codes. Both
  players are Blue, with one Foundry and one scrap bank. Each has their own
  tank, and both command and build.
- **Run-only.** Nothing carries over between runs except the best run
  (waves wiped out, then sector reached).

## Rules that keep it BZTOP
- **Scrap stays scarce** (see the factions doc). Each sector holds 60
  pieces (300 scrap), about one side's share of The Crossing. Waves are
  priced in scrap value, and their wrecks drop exactly that, so the income
  from a wave is at most its cost, and only if you kill it and haul the
  wrecks home. No upgrade adds income. The salvage rule keeps its default.
- Moving on is the pacing tool: fresh fields cost you your structures
  (towers, silos, depot, tech center stay behind) and a defended lift-off.
- Gorgers still eat scrap and feed the pits, so the Brood compete for the
  fields.
- **No Hive Core** in endless sectors. It is a Foundry variant, and killing
  it would end the run as a "victory".

## PR A: one sector (built)
- `SectorLayout` generates the sector from a seed: 3600×2400 px, the entry
  on a random edge, the exit on the opposite one, a Maw on each other edge,
  2 pits, 4 Expand markers, 5 scrap fields (one near the entry), up to 14
  landforms, 4 rubble/swamp patches and up to 2 lakes.
  - **Soundness by construction:** straight corridors from the entry to
    the exit, every Maw and every pit are kept clear of steep landforms and
    lakes. The ground within 120 px of fields, pits and Expand markers
    stays open.
  - **Soundness checked:** the real `Heightfield` is built and sampled
    along the corridors, in the clear discs at the entry and exit, and round
    the key points. The landform nearest a blocked point is dropped until
    none is blocked. The height field blocks pockets cut off from the main
    open ground, so open key points are connected.
  - **Tested** over 30 seeds: everything open and inside the map, the
    scrap budget exact, and the Foundry footprint at the entry flat enough
    to deploy.
  - First version (9 landforms, corridors to every field too) left the
    maps flat in the middle, with every ridge pushed to the edges. Dropping
    the field corridors and trying 14 landforms gave more relief. Steep
    ridges still sit mostly near the edges.
- `SectorBuilder` fills `endless/sector.tscn` before the scene enters the
  tree, so the height field and the navmesh see everything.
- `SiegeDirector` runs the waves:
  - the first after 75 s, then every 55 s;
  - each Maw announced 12 s ahead on the tacmap;
  - the budget is 60 + 30 per wave + 60 per sector, × 0.7 / 1.0 / 1.35 by
    difficulty, × `wave_scale` 0.4 since the Brood got cheaper and stronger
    (2026-12-28);
  - units unlock by wave: Skitter 1, Stalker 3, Brute 7;
  - at most 45 wave units alive;
  - Gorgers from wave 3, 2 at most.

  Pits send small waves of their own (2 every 105 s, at most 3 alive), and a
  new pit grows every 150 s.
- `RunState` (static) holds the run: seed, depth, waves sent and wiped out,
  and kills. The best run is saved in `settings.cfg`.
- UI: ENDLESS page in the main menu; WAVE / NEXT / SECTOR in the top bar;
  OVERRUN screen; NEW RUN in the pause menu.

## Chokepoints (generator pass)
- A **wall** of ridge pieces (110–140 px radius, 200–260 px high, so their
  flanks are cliffs) crosses each sector at 50–60% of the way from the entry
  to the far edge. It runs past both side edges.
- It has **one or two gaps** (two in 65% of sectors), each 280–340 px wide.
  Corridors cross a gap straight along the entry's normal, 160 px each way.
  Two gaps need at least 150 px of wall between them, or the sector keeps one.
- A wall stretch ends 0.9 of a radius from its gap, at the cliff edge, so the
  gap is open for about its drawn width.
- **Sides.** The front (the two front Maws, the exit, every pit and Expand
  marker) lies beyond the wall, and pits and markers sit at least 200 px past
  it. The front is reached only through the gaps. The base side holds the
  entry, the home field, a safe second field and the flank Maw.
- **Flank.** The flank Maw (`maws[2]`) sits on the base side, at least 300 px
  behind the wall and 1200 px from the entry. `SiegeDirector` sends waves
  from it only from `split_wave` on: the flank opens with the split waves.
- **Throats.** No non-wall landform or lake comes within 150 px of a gap's
  throat. `_repair()` drops wall pieces only after every other landform.
- Tests: one or two gaps; at least 95% of the lines across the wall (outside
  the gaps) blocked; each gap open on its throat and 150–420 px wide; the side
  rules. All over the same 30 seeds as the soundness test.

## PR B: move on
- **Lift Point and carry-over: built.**
  - It opens after `sector_quota` (5) waves cleared in the sector, and stays
    open.
  - A packed Foundry driven into its 220 px ring starts a `lift_time` (20 s)
    countdown and a surge wave (`surge_scale` 1.5 x the wave's budget). The
    Foundry leaving the ring, deploying or dying aborts it.
  - At zero, every live Blue mobile unit in the ring (max_speed > 0, not on
    foot, not a player's or remote pilot's body) comes along, with its health
    ratio. Cargo goes into the bank, which carries over. Static structures
    (Gun Tower, Silo, Depot, Tech Center) stay behind. The player's own tank
    is not carried.
  - The run goes one sector deeper; waves keep their global number.
  - Feedback: "LIFT n" over the lifting Foundry, a green ring with a
    progress arc, the alert names the abort rule, and a second alert fires
    once when the Foundry drops under 40% hull (`LiftPoint.LOW_HULL`).
- **Upgrades: built.**
  - After every `upgrade_every` (3) waves wiped out in the run, one pick is
    owed: three different upgrades are offered and the player picks one
    (click, or Alt+1/2/3). The game does not pause.
  - Upgrades last the whole run (all sectors) and apply to every Blue unit and
    building, present and future (UpgradeApplier). None gives scrap income;
    some are trade-offs.
  - The list (`RunUpgrade.POOL`, `data/endless/upgrades/`): Hardened Plating
    (+15% hull), Quick Breech (reload 15% faster), Overdrive (+10% top speed),
    Long Glass (+15% sight), Field Engineers (Foundry and Factory build 25%
    faster), Fast Drop (tank respawns 40% sooner), Stripped Armour (+15% top
    speed, -10% hull), Hot Barrels (reload 25% faster, -15% sight).
  - Offers are deterministic: run seed, waves cleared and picks made.
  - Guests see no pick panel yet (online picks come with PR C).
  - Trade-off cards (`RunUpgrade.is_trade_off`) are tinted amber.
  - Not built: waves past the quota raising the pick's tier.

## PR C: online co-op (built)
- Menu: ENDLESS > CO-OP ONLINE opens the lobby (same copy-paste codes as
  1v1); the host's START RUN starts it for both.
- Both players are Blue: one Foundry, one bank, one base. Each has a tank;
  both can select, order and build with every Blue unit and building. The
  guest's tank respawns free at `GuestPlayerSpawn` beside the host's and
  leaves no wreck scrap.
- `NetSession.mode` (VERSUS / COOP) is set by the host's load RPC, never by
  the guest's menu. `_load_sector` sends the run seed and depth; the guest
  mirrors the run (`RunState.follow`) before its scene loads, so both build
  the same ground. Every sector change goes through it, so both move on
  together.
- The host runs the siege, the Lift Point and the picks. It sends the run's
  state 4 times a second (waves, next-wave timer, Lift Point, offer,
  upgrades), so the guest's top bar, ring, "LIFT n" and pick panel follow.
- Run alerts (waves, Lift Point, upgrades) reach both players
  (`NetSync.alert_team`). Players take turns to pick an upgrade.
- Checked on Xvfb with two games: same sector seed, both tanks Blue, a
  forced lift-off takes both to sector 2, the guest's Alt+1 (pressed twice)
  fits one upgrade on both, a guest build order reaches the shared Foundry.
  1v1 still makes the guest Red.
- Two players get bigger waves: budget x `coop_scale` (1.5) and
  `coop_alive_bonus` (10) more wave units alive. Scrap is not scaled.

## Depth: rewards, modifiers, special waves (built)
Why each was chosen: `kb/decisions/2026-12-27-todo-owner-calls.md`.
- **Staying past the quota:** each extra wave counts double toward the next
  pick, and that pick offers 4 cards.
- **Upgrades that change how you play:** Dug In, Back Stab, Shaped Charges,
  Minefield. A HUD line shows the totals.
- **Sector modifiers** (`SectorModifier`), from the second sector: Night (sight
  -35%), Rich Vein (scrap +50%, waves +25%), Nest (pits breed faster, wrecks
  leave more), Silence (late warnings, waves -15%).
- **Special waves** every 5th: a swarm, hunters that go for the Harvesters, or
  a spearhead; 20% bigger.
- **Co-op:** name tag and own tacmap blip for the partner, "partner down"
  alert, ping (Y), and alternating picks (open to both after 20 s).

## Open ideas
- A skip for upgrade picks.
- Plain 1/2/3 for picks when no build menu is open, and a timer bar.
- More enemies (a Red commander in deeper sectors).
- Meta-unlocks.

## Persona review, PR C
BZ98 fan 7, StarCraft 2 6.5, pro FPS 6.5 (ship as a beta), pro RTS 6 (ship
as a beta).
- Applied: waves scaled for two players (all four: x1.5-1.6, not x2, scrap
  unscaled); alerts drop below the upgrade cards (3 of 4 saw the overlap).
- Left open for the owner:
  - (Built) Partner awareness (3 of 4): a name tag and a distinct tacmap blip on
    the other player's tank, a "partner down, respawn in n s" alert, a ping
    hotkey.
  - Shared control (3 of 4): show who gave an order or queued a build, or a
    short lock so two clicks don't fight.
  - (Built) Picks (all four): "first pick wins" is a race; alternate the pick, or
    show who picked and allow a veto.
  - Lift-off: warn when the other pilot is outside the ring (their tank
    respawns anyway, but they lose position).
  - A "co-op beta" label in the menu.

## Persona review, PR B
BZ98 fan 7.5, StarCraft 2 7, pro RTS 7, pro FPS 7; all ship.
- Applied: the lift-off countdown over the Foundry, the abort rule in the
  alert, the low-hull alert during a lift-off, trade-off cards tinted.
- Checked, no change needed: a wave wiped out during a lift-off still
  counts toward the next pick; one offer never repeats a card.
- Left open (above): the reward for staying, upgrade variety.

## Persona review, PR A
**Round 1** (BZ98 fan 6.5, StarCraft 2 6, pro RTS 6, pro FPS 5.5; three
said ship after fixes, the FPS player said don't ship as is):
- **Scrap leak (3 of 4).** In an unattended run, scrap on the map climbed
  from 300 to 720. Two sources added scrap nobody had paid for:
  - Brood wrecks at full value. The Brood cost nothing, so that was new
    income.
  - The player's free respawned tank, which dropped 50 per death.

  Fixed: Brood wrecks leave `brood_salvage` = 40% of their value (80% since
  2026-12-28, as the units got cheaper; 100% in NEST sectors) (Gorger
  cargo still drops whole, since it is eaten scrap). In endless, the
  respawned tank leaves nothing (`Respawner.wreck_salvage` = 0).
  Since 2026-12-27 a tank that respawns free leaves nothing in any mode.
- **Two new threats in one wave.** Stalkers and Gorgers both came at wave
  3. Now: Stalker at wave 4, Gorgers at 5, Brute at 8.
- **Warnings.** They now come 20 s ahead (was 12 s) and say the direction
  from your Foundry and what is coming ("from the north-east: 3 Skitters,
  1 Stalker").
- **No front.** Two Maws now sit on the edge across from the entry, with
  one flank Maw. From wave 6, waves split 60/40 between two Maws. At most
  30 wave units are alive (was 45), so fights stay readable.
- **Not done yet:** generated chokepoints (ridge or lake gaps 150–250 px
  wide between the entry and the middle) and steep relief biased toward
  the interior. That is the next generator iteration.
- **Rejected:** pacing advice that contradicted itself (first wave at 45,
  50 or 110 s); it stays at 75 s. Also rejected: making the replacement
  tank free or invulnerable, which would extend the pilot loop the owner
  turned down.
- **Ideas for PR B:** a lift-off surge at 1.5× the wave budget, upgrade
  trade-offs (+damage / −hull), staying past the quota should pay more.

**Round 2** (BZ98 fan 7.5, StarCraft 2 7.5, pro RTS 7, pro FPS 6.5; all:
ship PR A):
- All four agree the next step is **generated chokepoints**: one or two
  lanes 150–300 px wide, with cliffs or lakes either side, between the
  Maws and the base, plus steep relief in the interior. To be done as a
  generator pass before PR B.
- Done: scrap fields stay at least 500 px from every Maw. The home field
  was already within 450–650 px of the entry.
- Done: the free starting Harvester's wreck leaves no scrap either (its
  cargo still drops).
- **Scrap balance** (unattended run, seed 1, bank plus map): it starts at
  360 (60 banked, 300 in fields) and ends at about 424 after 10 Brood
  kills. That is +65 over the run, all from Brood wrecks at 40%. Before
  the fixes, the same run made about +400.
- Two reviewers misread the respawn change. The player's tank still
  respawns free in endless; only its wreck leaves no scrap.
- Kept as ideas: a named set-piece wave every 5th wave; a bonus for
  clearing a wave before the next warning; the lift-off timer extending
  while Brood are near the ring (PR B).
