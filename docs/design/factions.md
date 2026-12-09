# Factions: a design doc to iterate on

Status: draft for discussion (Dec 2026). No code depends on it. Nothing here is decided except what is marked **Decided**.

## Decided
- Team **colour** is separate from faction (done: template sprites, `TeamPalette`, picker, online sync). A faction is *rules + roster + look*, never a colour.
- Scrap stays scarce and contested (`scrap-scarcity-is-core`); a faction must not fix pacing with more income. Bigger maps are the pacing tool.
- Aesthetic: military retro-futuristic (Battlezone 98 spirit); all names, shapes and art original.
- Factions are not chosen yet in depth: this doc exists to choose.

## What exists today (the hooks)
- One army for both sides: 3 vehicle classes by role (Scout, Light, Heavy, Rocket, Assault, Sentry, Artillery), support (Harvester, Constructor, pilot on foot), 2 mobile buildings (Foundry, Factory), 4 structures (Gun Tower, Scrap Silo, Tech Center, Repair Depot), mines and mortar.
- Content is data: `data/units/*.tres` (`UnitStats`), `data/buildables/*.tres` (`BuildableData`: scene, cost, build time, AI profile, `requires` tech), each producer's `buildables` list = its build menu and hotkeys.
- AI: `CommanderAI` + `CommanderDifficulty` + `AIProfile` resources; difficulty never touches income.
- Art: part lists in the graphics skill make sprites, models, icons; `TeamPalette` recolours any of it.
- `Team.Id` (BLUE, RED, NEUTRAL) is both "side" and "slot"; 97 call sites. Keep it as the side; add faction as another per-side value (e.g. `Team.faction_of(id)`), not a rename.

## What "more factions" could mean (pick one depth)
| Depth | What differs | Work | Risk |
|---|---|---|---|
| A. Same rules, new look | Silhouettes, names, art, maybe sound. Stats shared. | Graphics-skill part lists + a per-faction sprite set (the template shader already recolours). Almost no code. | Factions feel like skins. |
| B. Shared core + a few unique things (recommended start) | Common base (Foundry, Constructor, Harvester, Scout) plus 2-3 unique units/structures or one signature ability per faction, in a per-faction build menu. | New `.tres` + scenes + art; `faction` value on a side picks the menu lists and AI roster; tutorial and balance mostly untouched. | Balance doubles per pair; keep uniques role-distinct, not stat-distinct. |
| C. Fully asymmetric | Different economy, tech, unit rules per faction. | Large: economy, tech tree, AI per faction, tutorial per faction, balance matrix. | Scrap scarcity and the 1v1 online balance are easy to break. |

Recommendation: do **A first** for the second faction's identity (cheap, shows if the look carries), then **B**. Defer C until A and B show what players want.

## Axes a faction can differ on (to choose from)
1. **Mobility vs armour** (fast hover raiders vs slow heavy fortress units).
2. **Base style**: mobile (like now) vs semi-static; how bases deploy.
3. **Scrap use**: salvage specialists, wreck scavengers, harvesters that carry more but are fragile. Careful: this touches scarcity.
4. **Information**: scouting, scanner, fog tools; mines and decoys; the Disguise mechanic already exists (`disguise_team`).
5. **Support**: repair, rally, and the pilot-on-foot loop (the user rejected extending that loop, so keep it out).
6. **Weapons identity**: ballistic vs rocket vs beam; lobbed vs direct (the heightfield already matters for both).

## Candidate concepts (names are placeholders, all original)
- **Core Guard (today's army)**: balanced hovertanks, mobile Foundry. Baseline.
- **Raiders**: light, fast, cheap; weak armour; strong scouting and mines; wins by tempo and map control.
- **Bulwark**: slow, thick, static defences and artillery; wins by holding ridges and high ground (high-ground bonus already exists).
Three is enough to discover what is fun; more is cheap once the faction hook exists.

## Technical shape (for depth B)
- `FactionData` resource: id, display name, build lists per producer, AI roster, art set name, short description. One `.tres` per faction in `data/factions/`.
- `Team.faction_of(id)` set at match start, like `paint_colors`; the build menu and `CommanderAI` read the faction's lists instead of the producer's fixed list (producers keep a default).
- `SpriteCatalog` looks up `sprites/<faction>/...` with fallback to shared art.
- Menu: faction next to Team colour in Settings and in the online lobby; host settles it like colours.
- Tests: every faction's buildables load, have art, icons and AI profiles; the AI can win a short soak.

## Open questions (please answer or react)
1. Which depth to start with: A, B, or something else?
2. How many factions for the first release: 2 or 3?
3. Should a faction be tied to a colour (instant recognition) or fully independent of it?
4. Should online players be able to pick different factions (needs the balance matrix), or same-faction mirrors first?
5. Any themes you want, or want to avoid?
6. Is a campaign / story per faction in scope, or skirmish and online only?
7. How much new art per faction is acceptable (the art pipeline is code-driven, but each unit still needs design review)?

## Suggested next steps
1. You pick depth and a theme per faction (a page of notes is plenty).
2. I draw cards (`sf.py card`) for 3-4 units of the first new faction for your review, before any code.
3. Then the `FactionData` hook and one playable faction, behind a setting, with the AI able to use it.
