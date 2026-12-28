# Factions: a design doc to iterate on

Status: draft for discussion (Dec 2026). No code depends on it. Nothing here is decided except what is marked **Decided**.

## Decided
- Team **colour** is separate from faction (done: template sprites, `TeamPalette`, picker, online sync). A faction is *rules + roster + look*, never a colour.
- Scrap stays scarce and contested (`scrap-scarcity-is-core`); a faction must not fix pacing with more income. Bigger maps are the pacing tool.
- Aesthetic: military retro-futuristic (Battlezone 98 spirit); all names, shapes and art original.
- **Depth B** (shared core + unique units), with more asymmetry considered where it is cheap (owner, Dec 2026).
- **Three factions** in the first release; faction is independent of colour; online players each pick their faction (so a balance matrix is needed).
- **Theme**: stays retro-futuristic. A BZ-style war between two human powers (like CCA vs NSDF) plus an **alien** faction loosely inspired by xenomorphs in style and detail (all original, no copied designs).
- **Story**: a campaign per faction, each showing different points of view of the same conflict, is in scope (later, after the faction hook and skirmish work).
- **Art**: full freedom for me, each unit still shown as a card before export.

## What exists today (the hooks)
- One army for both sides: 3 vehicle classes by role (Scout, Light, Heavy, Rocket, Assault, Sentry, Artillery), support (Harvester, Constructor, pilot on foot), 2 mobile buildings (Foundry, Factory), 4 structures (Gun Tower, Scrap Silo, Tech Center, Repair Depot), mines and mortar.
- Content is data: `data/units/*.tres` (`UnitStats`), `data/buildables/*.tres` (`BuildableData`: scene, cost, build time, AI profile, `requires` tech), each producer's `buildables` list = its build menu and hotkeys.
- AI: `CommanderAI` + `CommanderDifficulty` + `AIProfile` resources; difficulty never touches income.
- Art: part lists in the graphics skill make sprites, models, icons; `TeamPalette` recolours any of it.
- `Team.Id` (BLUE, RED, NEUTRAL) is both "side" and "slot"; 97 call sites. Keep it as the side; add faction as another per-side value (e.g. `Team.faction_of(id)`), not a rename.

## What "more factions" could mean (pick one depth)
| Depth | What differs | Work | Risk |
|---|---|---|---|
| B. Shared core + a few unique things (recommended start) | Common base (Foundry, Constructor, Harvester, Scout) plus 2-3 unique units/structures or one signature ability per faction, in a per-faction build menu. | New `.tres` + scenes + art; `faction` value on a side picks the menu lists and AI roster; tutorial and balance mostly untouched. | Balance doubles per pair; keep uniques role-distinct, not stat-distinct. |
Chosen: **B**, leaning toward more asymmetry where it is cheap (a different base style, an alien-only mechanic) without rebuilding the economy or tech tree (C). The alien faction is the natural place to push this.

## Axes a faction can differ on (to choose from)
1. **Mobility vs armour** (fast hover raiders vs slow heavy fortress units).
2. **Base style**: mobile (like now) vs semi-static; how bases deploy.
4. **Information**: scouting, scanner, fog tools; mines and decoys; the Disguise mechanic already exists (`disguise_team`).
5. **Support**: repair, rally, and the pilot-on-foot loop (the user rejected extending that loop, so keep it out).

## Candidate concepts (names are placeholders, all original)
Three factions, two human powers in a BZ-style rivalry plus aliens:
- **Core Guard (today's army)**: balanced hovertanks, mobile Foundry. The disciplined regular army; baseline.
- **Bulwark Pact (second human power, placeholder)**: the rival state. Slow, thick armour, static defences and artillery; wins by holding ridges and high ground (high-ground bonus already exists). Industrial, angular, riveted look.
- **The Brood (aliens, placeholder)**: biomechanical, organic curves over hard shells, dark glossy chitin with the team colour as bioluminescent markings (fits the template shader: team paint = glowing veins and plates). Fast, cheap, fragile swarm units; scouting and mines as spores or burrowing; a base that grows instead of deploying (semi-static, spreads like a hive). Signature ideas: units that heal on wrecks they consume (careful with scrap scarcity: no extra income), one heavy that sacrifices speed for armour. Wins by tempo and map control.
Faction does not decide colour: the Brood can be blue, Core Guard can be green.

## Technical shape (for depth B)
- `FactionData` resource: id, display name, build lists per producer, AI roster, art set name, short description. One `.tres` per faction in `data/factions/`.
- `Team.faction_of(id)` set at match start, like `paint_colors`; the build menu and `CommanderAI` read the faction's lists instead of the producer's fixed list (producers keep a default).
- `SpriteCatalog` looks up `sprites/<faction>/...` with fallback to shared art.
- Menu: faction next to Team colour in Settings and in the online lobby; host settles it like colours.
- Tests: every faction's buildables load, have art, icons and AI profiles; the AI can win a short soak.

## Open questions (please answer or react)
Answered by the owner (Dec 2026); the new open questions are below.
1. Depth: B.
2. Factions: 3 total.
3. Tied to colour: no, independent.
4. Online: each player picks a faction.
5. Themes you want, or want to avoid? One faction should be aliens. They
   should be slightly based on xenomorphs (in terms of style and any detail you
   like). Also we want to keep the overall theme still retrofuturistic, so we
   should have a similar battle like in the original BZ (which was CCA vs NSDF),
   here we could have something similar to that.
6. Is a campaign / story per faction in scope, or skirmish and online only? Yes,
   a campaign with story per-factions (which show different points of view of
   different missions) is in the scope
7. How much new art per faction is acceptable (the art pipeline is code-driven, but each unit still needs design review)? You have full freedom.

## Answers to the second round (owner, Dec 2026)
1. The second human power gets a **smaller** roster than Core Guard; try it and see how it sticks.
2. The Brood base is **fully static**, but it must **expand** (it has to keep growing to keep producing and reaching scrap).
3. In Battlezone, scrap is **bio-metal**. The Brood are creatures born from bio-metal: they **eat** it and **drop** it when they die. Scrap stays scarce: eating and dropping move the same pool around, they do not add income.
4. Campaign: **one story arc per faction**; most missions are specific to a faction, some are **shared** (the same battle seen from both sides).

## Brood design after the first persona review (Dec 2026)
Five reviewers (BZ fan, H. R. Giger, StarCraft 2 player, RTS pro, FPS pro) looked at the first drafts. They agreed on every point:
- Draft 1 read as "Core Guard tanks wearing spikes": rectangles, barrels, radial spikes, round glow dots, three scales of one unit.
- Fixes applied in draft 2: a head-and-tail axis per unit (skull, tail, jointed legs), paired ribs instead of radial spikes, weapons as organs (jaws, bone lance, ribbed launcher) rather than barrels, team colour running as **veins** with one **weak-point sac** per unit, and a distinct anatomy for each unit.
- Gameplay notes: units differ by behaviour, not only stats; every unit has a visible weak point (sacs take extra damage); Brood kills drop scrap that the Core Guard can also take, so killing them denies the Brood.

**Static base, expanding by creep (all five reviewers proposed the same shape):**
- A fixed **Hive Core** is the Foundry equivalent. Brood structures can only be built on **creep**, a bio-metal slick that spreads from the Core and from cheap, fragile **Tendrils** (creep nodes). Creep grows slowly and faster when fed scrap, so expansion is a scrap commitment.
- Killing a Tendril retracts its creep and buildings cut off from creep stop working: expansion is a visible, raidable weak point. Units on creep move faster and regenerate; off creep they are normal.
- First building list (keep it short): Hive Core, Spawning Pit (units hatch visibly), Tendril, Gut (scrap store and drop-off), Thorn Spire (defence, also mines/scouting), Evolution Chamber (tech, unlocks the Brute).
- The Gorger harvests and eats wrecks; scrap pool unchanged. The Gorger can also morph into a building on creep, spending its load, which makes losing one a real loss (proposed by one reviewer, to evaluate).

## Brood unit drafts: review outcome (Dec 2026, four rounds)
Images: `docs/design/factions/brood-draft-3.png` (before) and `brood-draft-4.png` (latest: Skitter scout, Stalker light, Brute heavy, Gorger harvester). Code: `.claude/skills/graphics/scripts/sfgfx/brood.py` (not exported, not in the game). View with `sf.py sheet skitter stalker brute gorger`.
- Round 4 verdicts: BZ fan, Giger and RTS pro approve as a **first set, with conditions**. Earlier rounds fixed: tank-with-spikes look, shared template, central "rail" read as a barrel, faint team halo (now solid team paint pads on the body).
- Open art conditions: (1) Skitter vs Stalker size/posture (reviewers disagree: bigger and bolder vs smaller and thinner; kept in between), (2) Gorger's amber gut clashes with a red team (consider a non-amber hue, but amber is the scrap colour), (3) Brute needs a clearer weapon read, (4) Brute and Gorger shapes still similar (round body plus glow), (5) a lighter carapace rim for ground contrast, (6) nothing yet reads "scrap-coloured sinew" (bio-metal born).
- Not drawn yet: Hive Core, Tendril, Spawning Pit, Gut, Thorn Spire, Evolution Chamber, scrap-clot drop.

## Brood redesign after the owner's rejection (Dec 2026, four more rounds)
The owner rejected draft 4 ("still look like ships, not aliens; more grotesque; Giger more exigent") and asked for four more iterations. Scores (5 reviewers, Giger strict):
| Round | Main change | Scores |
|---|---|---|
| N1 | Spine anatomy: ribcage over flesh, dorsal tubes, vertebral tails, knuckled limbs | 3-4/10 ("spiders and scorpions") |
| N2 | Craniums, bone ribs, steel hoses, bent spines, Skitter as a hand | 4/10 ("cranium invisible, ball-joint toys") |
| N3 | Pale cranium as the biggest shape (40%), banded folded limbs, silver body, weak points | 4-5/10 ("chrome egg, metal again") |
| N4 | Matte bone-grey skull with sockets, black-green chitin, bile flesh, grey bone spikes, vertebra chains, one fed team sac, thicker limbs | 5-6/10 |

Verdict on N4: four reviewers accept it as a **placeholder first version** for the game (alien, not ship; grotesque only halfway); Giger: "placeholder for mechanics testing only". After the review a small touch-up (lighter chitin, bigger team sacs, pale Skitter palm, no elbow spurs) was made that the reviewers have not seen yet; it is shown with the campaign's first review. Latest images: `docs/design/factions/brood-draft-8.png` (close-ups and game size, red and blue) and `brood-draft-8-battle.png`.
Next art pass (all reviewers): fuse the skull into the body (chitin flowing over its back, black sockets, toothed front edge); cut spikes about 70% and use smooth ribbed tubes; bigger, lumpy team sac and no ground smear; lift body value from the ground; Skitter fingers splayed; separate the Brute's scythes.

Team colour (owner, 2026-12-27, in the game): the first step of this pass. **Thin lines of team-coloured hide on the skulls** (two on wide skulls, one on narrow ones; a full crest was too much) and **back plates of hide**; the Skitter wears it over the back of its palm and the Spawning Pit as torn petals round its mouth. Measurements: `kb/findings/brood-team-colour.md`. The hide (not the skull lines) **glows and breathes**: it swells and fades every 3.6 s, each unit out of step.

Skulls (owner, 2026-12-27): **they stay as they are**. A shell growing from the shoulders over the skull, to fuse it into the body as the reviewers asked, was drafted and rejected.

Build (owner, 2026-12-27): the Brood is **slim rather than bulky**. No bigger team sacs, against what the reviewers asked; judge every new shape by this. Legs, ribs and the dark shell's brightness stay as they are. The Skitter's fingers are splayed and the Brute's scythes open slightly away from its skull. The Brute's body is 20 % narrower than first drawn.

## Suggested next steps
1. Draw cards (`sf.py card`) for 3-4 Brood units, to judge whether the xenomorph-inspired look reads at game size with team-colour markings. Reviewed before any code.
2. Then the `FactionData` hook and one playable faction, behind a setting, with the AI able to use it.
3. Faction picker in Settings and the online lobby; balance pass for pairings.
4. Second human power, then campaign.
