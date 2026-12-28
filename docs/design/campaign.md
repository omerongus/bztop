# Campaign 1: First Contact (Core Guard)

The first story arc, played as the Core Guard against the Brood. It is the first place the Brood appear in the game. The other arcs (the Brood's own, the Bulwark Pact's, and the shared missions) come later; see `factions.md`.

## Story in one paragraph
A Core Guard salvage wing works the Shattered Basin for bio-metal scrap. Survey crews stop reporting. Something is eating the scrap fields: creatures that are made of bio-metal, grow from it, and drop it again when they die. Command first calls them a rival salvage outfit with strange hulls. By the last mission the wing knows it is fighting a nest that spreads, and it must burn the Hive before the Brood cover the basin.

## Voices
The campaign speaks through radio lines: in the mission panel (each line is a step), and in the alert feed when the player loses a unit or kills a named enemy (`losses` and `kills` in the mission: Mirek reacts when the Harvester dies, and to each pit burned).
- **Colonel Varga** (Command): dry, sure it is a rival salvage outfit until mission 3.
- **Sergeant Mirek** (wingman, drives the Harvester in mission 1, later the convoy): sees things first, jokes when scared.
- **Cinder**: the player's callsign.
The lie ("rival outfit with strange hulls") runs through missions 1-2; the reveal comes in mission 3 when the first pit grows ("Command, they're *growing* out of the scrap"). Every mission ends with one story line on the complete screen.

## Missions (revised after the first review round)
| # | Title | Map | Player starts with | New Brood | Win | Lose |
|---|---|---|---|---|---|---|
| 1 | Silent Survey | small | tank, deployed Foundry, 1 Harvester, 40 scrap | Skitter, Gorger, Stalker | beat the raid on the Foundry | Foundry destroyed |
| 2 | Dig In | medium | tank, packed Foundry, 1 Harvester, 140 scrap, 2 fields near base | Brute | hold 4 waves (about 4 minutes) | Foundry destroyed |
| 3 | Spreading | medium | tank, deployed Foundry + Factory, 2 Harvesters, 300 scrap, ruined outpost with a working Gun Tower | Spawning Pit (grows new pits) | no Spawning Pit left | Foundry destroyed |
| 4 | Burn the Hive | large | tank, packed Foundry, 2 Harvesters, 500 scrap | Hive Core | Hive Core destroyed | Foundry destroyed |

Economy rule for every mission: the player always has Harvesters and fields near the base; killing Brood refunds scrap like any wreck; starting scrap is kept low so the rest is earned.

### 1. Silent Survey
1. Varga: Survey Team Four went quiet at the north wash; Mirek takes the Harvester up, Cinder escorts.
2. Reach the north field (marker).
3. Ambush: three Skitters burst out of the scrap and go for the **Harvester**. Destroy them.
4. Mirek: "Something is eating the field." A Gorger walks in and swallows scrap. Kill it: it drops what it ate.
5. Bring 80 scrap home (the Harvester or your own cargo, including what the dead Brood drop). Spending it does no harm, and until the raid only Harvesters can be built.
6. Raid on the Foundry: four Skitters and two Stalkers (the Foundry repairs tanks fighting near it). Destroy them all. Outro: "Rival outfit, Colonel? Their wrecks are still warm. And soft."
If the Harvester dies the mission goes on (Mirek says so on the radio); you bank the scrap yourself. The north wash is the only field, so the Harvester goes there on its own.

### 2. Dig In
1. Deploy the Foundry at the plateau marker.
2. Build a Factory (80) **or** a Constructor and a Gun Tower (115): 140 scrap can't buy both before the first wave (50 s).
3. Four waves, 50 s apart, each announced 10 s before with the side it comes from. Waves: 5 Skitters + Stalker; 4 Skitters + 2 Stalkers at the Harvester, wherever it works; a Brute + 3 Skitters + Stalker; 2 Brutes + 3 Stalkers + 2 Skitters.
4. Mirek's convoy arrives: win. Outro: "They didn't retreat. They went back down into the ground."

### 3. Spreading
- Two Spawning Pits wake at the start; a third grows in the player's own north field at 70 s (the reveal: "It's a brood."). Each sends a wave of 2-3 units every 45 s, at most 5 of its units alive.
- Every 90 s, while any pit lives, a new pit grows at the next expansion marker (6 markers, those by scrap fields first), with a radio line ("Another pit is growing! Check the tacmap.").
- A Gorger lives by each pit and eats the nearest field, then carries it home: the pit stores what it is fed and, after a 4 s gestation, hatches a Skitter per 60 scrap (at most 6 fed Skitters alive per pit, apart from its waves; leftover food waits). Kill Gorgers on the way and the scrap is yours.
- A ruined survey outpost with a working Gun Tower stands between base and pits: a place to hold.
- The panel shows "Pits left: N". Win: none left. The reveal plays when the first new pit grows.
- Outro: "Every pit we burn leaves scrap behind. They are made of it, Colonel. Same as our tanks."

### 4. Burn the Hive
- Large map. The Hive Core sits behind two outer Spawning Pits and a rock wall with two passes. The outer pits spawn Brutes (the first after 2 and 2.5 minutes, then one every 60 s, at most 2 each): killing them stops the Brutes. Both down grants 300 scrap.
- Steps: deploy the Foundry; build a Factory; destroy the outer pits (with a bonus line); bring the Hive Core under half health; it **rages** (7 Skitters burst out of it, then 2 Brutes 6 s later); destroy it.
- Outro: "The Hive is ash. The scrap it was made of is still out there. So are the others."

## The Brood in the game (first version)
The Brood are an enemy in this arc, so they need no build menu and no commander AI. Their base is static: buildings that spawn units on a timer and send them to a marker.

| Unit | Role | Speed | Health | Weapon | Scrap value |
|---|---|---|---|---|---|
| Skitter | swarmer/scout | very fast (340) | 35 | Bite: 95 px range, 5 damage every 0.5 s, 40% against armour | 20 |
| Stalker | line unit | 270 | 90 | Acid spit: 340 px, 16 damage every 1.1 s, slow shots you can dodge, 60% against armour | 40 |
| Brute | heavy | 170 | 320, armoured | Scythes: 125 px, 45 damage every 1 s: the building breaker | 90 |
| Gorger | harvester | 200 | 160 | none; eats scrap (40 capacity) and unloads it into a Spawning Pit or the Hive Core, which hatch a Skitter per 60 after 4 s | 40 + what it carries |

| Building | Health | Does |
|---|---|---|
| Spawning Pit | 900 | spawns a wave (2-4 units from its list) every N s, up to a cap alive, and sends them to a target marker |
| Hive Core | 2500 | the Brood's "Foundry": the Brood lose when it dies; sends packs (Skitter, Stalker, Skitter) every 50 s from 1:30, at most 8 alive |

Rules kept:
- Scrap stays scarce: Brood waves are scripted and capped, and a dead Brood drops its scrap value like any wreck, so the amount of scrap in play stays near a normal match.
- The Brood eat scrap: a Gorger takes it from fields and feeds it to the pits, which turn it into Skitters (60 scrap each; a dead Skitter drops 20, so feeding drains the map). Mirek warns, and the pit is pinged on the tacmap. Killing a Gorger gives back what it carries. In mission 1 there is no pit: the Gorger fills up and waits to be killed.
- No Core Guard art is reused for the Brood: units and buildings are drawn with the Brood kit.

## Engine work
- Missions become a general thing. A mission names its map. The tutorial and the campaign are two catalogues of missions; progress is saved per catalogue.
- A MISSION FAILED screen (Retry, Main menu) when your Foundry dies (and later, other fail conditions).
- New goals: `survive` (seconds, with a countdown), `destroyed_named` (no enemy left with that name, e.g. "Spawning Pit"), `scrap_delivered` (scrap brought home, spent or not), `health_below` (an enemy named X under N%), `own_any` (any of several unit names).
- New actions: `spawn_wave` (a list of Brood units at a marker, sent to another marker), `start_expansion` (new pits grow at expansion markers over time), `start_spawners` (wake the pits up).
- A `BroodSpawner` building component (timer, list, cap, target marker).
- Main menu: a CAMPAIGN page beside TRAINING.

## Review notes kept for later
- A pilot moment (bail out, steal a tank) in one mission.
- Weak points (2x damage at the back sac) and Brute front armour (FPS reviewer): needs directional damage, next pass.

## Open questions for later
- The Brood's own arc and the Bulwark Pact arc.
- Whether Brood ever get a commander AI for skirmish (needs creep and a build list).

## Where it lives (first version)
- Missions: `campaign/missions/*.tres` (TutorialMission with `map` and `outro`), listed by `CampaignCatalog`; played by the `TutorialDirector` with `campaign = true`.
- Maps: `world/campaign/mission_0N.tscn`, generated by `tools/gen_campaign_maps.py`.
- Brood: `units/brood/` (scenes, `Brood`, `BroodSpawner`, `BroodExpansion`), `buildings/hive_core.tscn`, stats in `data/units/`, weapons `bite`, `acid_spit`, `scythes`, AI profiles `brood_melee` and `brood_spitter`.
- Main menu: CAMPAIGN page; missions unlock in order.
