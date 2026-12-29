# BZTOP: development notes

How the game is built: running it, releases, the full controls, the architecture and its modules. The pitch is in the [README](../README.md); design documents are in [`design/`](design/).

BZTOP is a hovertank action-RTS in Godot 4.8 (GDScript). It is original IP, with its own names, units and lore. Its working title was SCRAPFRONT. Saves made under that name (`user://settings.cfg` in the sibling `SCRAPFRONT` folder) are copied over once at startup by `SettingsStore.migrate()`. The game is shown top-down. The code keeps simulation and presentation apart, so an isometric or 3D view (or a player option between them) can still be added; see *Presentation* below.

## Run
Open the project in Godot 4.8 and press F5. The main scene is the main menu (`ui/main_menu.tscn`), with these orders:
- **PLAY**: a skirmish against the Red AI commander. Pick the map first: **Shattered Basin** (`world/map_02.tscn`, large) or **The Crossing** (`world/map_01.tscn`, small).
- **BRIEFING**: what the game is about.
- **CAMPAIGN**: *First Contact*, four missions against the Brood.
- **ENDLESS**: the endless siege, solo or online co-op (both players Blue, one shared base). A generated sector, Brood waves that never stop growing, and your best run saved. The design is in [`design/endless.md`](design/endless.md).
- **TUTORIAL**: four training missions.
- **ONLINE 1v1**: peer to peer, experimental.
- **SETTINGS**.

Settings, tutorial and campaign progress, and the best endless run are saved to `user://settings.cfg`.

In a skirmish, your Foundry starts **packed**: select it and press H to deploy it (or E to drive it somewhere and deploy there). Destroy the Red Foundry to win; lose yours and you lose. `world/test_arena.tscn` is a small sandbox for tuning (no commander, Foundries start deployed).

## Releases
Push a tag (`git tag v0.1.0 && git push origin v0.1.0`) and `.github/workflows/release.yml` builds Linux, Windows, macOS (universal, ad-hoc signed, not notarised) and web, and attaches the zips to a GitHub release. The same tag publishes the web build at <https://omerongus.github.io/bztop/> (GitHub Pages). Pull requests build the same zips as run artifacts. The export presets are in `export_presets.cfg`; the Godot version is pinned in the workflow and `tools/godot.sha512`. The web zip must be served over HTTP.

## Controls
The defaults; most keys can be changed in Settings > Keys.

| Action | Input |
|---|---|
| Move (screen directions) | W A S D |
| Aim turret | Mouse |
| Boost | Shift |
| Fire cannon / machine gun | LMB / RMB |
| Get out of your vehicle / get into an empty one nearby (any team: steal sniped vehicles) | Space |
| Build at the building shown in the build panel — Foundry: Harvester / Scout / Sentry / Constructor / Factory; Factory: Light Tank / Heavy Tank / Artillery / Rocket Tank / Assault Tank | 1 – 5 |
| Switch the build panel between your Foundry and Factory (or click its tab, or select the building) | Tab |
| Cancel last build order (full refund) | X |
| Move your Foundry's rally point (where new units gather) to the cursor | R |
| **Commanding (any time)** | |
| Select your combat units near you (tap again: wider, then all) | Q |
| Order at cursor: move there / attack the enemy unit or building under it | E |
| Follow me / Hold position / Return to base | F / H / G |
| Switch move mode: **Sweep** (shortest route, fights what it meets) / **Rush** (boost, fastest route around slow terrain, never stops) — hold Alt to use the other mode for one order | V |
| **Foundry** (select it: Ctrl+click it, or click its tile at the bottom) | E = pack up, drive to the cursor and deploy there · H = deploy here |
| **Constructor** selected: place a Gun Tower / Scrap Silo / Tech Center | Z / C / T, then LMB or E on the spot (Shift keeps placing; RMB / Esc cancels) |
| Clear selection | Esc |
| Pause menu (resume, restart, map, settings, main menu, quit) | P, or Esc with nothing selected |
| Select a squad (Shift adds): your units that stand together, one card each at the bottom | F1–F8 |
| Tie the selection together as a squad that stays one when it spreads out (with nothing selected: untie it) | Ctrl+F1–F8 |
| **Command map**: the minimap, large, with an icon per unit and the list of every squad | J (hold) |
| **HUD (mouse)**: clicking a panel never fires your weapons | |
| Build / cancel an order | Click a build button / click an order in the queue |
| **Remote selection**: a squad | Click its card (Shift adds) |
| **Remote selection**: single units of a squad | Click a row over its selected card, or drag over several |
| **Remote selection**: all units of a type, anywhere | Double-click the row of one of them |
| **Remote selection**: units in an area | Click (around a spot) or drag (box) on the minimap or the command map; Shift adds |
| All units of a type on screen | Ctrl + double-click one of them |
| Collapse / expand the build buttons | B |
| Order the selection to a map position | Right-click the minimap |
| Swap the secondary weapon (machine gun / mortar) | N |
| Lay a mine behind your vehicle (8 scrap, 10 per team) | M |
| Constructor: build a Repair Depot (50 scrap; repairs and rearms your units within 160 px) | U |
| Ping your partner at the cursor (online co-op) | Y |
| **Command mode (hold Ctrl)**: weapons off | |
| Select unit / box select (Shift adds) | LMB click / drag |
| Order at cursor (move / attack) | RMB |
| Debug overlay (numbers, AI states, orders, paths, Red commander status; hidden by default) | F12 |
| Game speed x1 / x2 / x4 (testing) | F11 |

## Architecture

### Presentation (simulation vs view)
The game is simulated on a **flat 2D ground plane**: every Node2D position is a ground coordinate (px), rotations are headings on that plane (`Unit.hull` / `Unit.turret` are logical pivots), physics, navigation and AI are 2D. **Nothing in the simulation draws itself or converts the mouse.** A `WorldView` (`view/world_view.gd`, Strategy + Abstract Factory) presents the plane:
- entities call `WorldView.attach(self, kind)` in `_ready()`; the view builds their visual (`KIND_UNIT`, `KIND_FOUNDRY`, `KIND_BLOCK`, `KIND_TERRAIN_ZONE`, `KIND_SCRAP_FIELD`, `KIND_SCRAP`, `KIND_PROJECTILE`, `KIND_GROUND`);
- transient effects go through `WorldView.effect(tree, EFFECT_EXPLOSION, ground_pos, params)`;
- every screen/ground conversion goes through the view: `mouse_ground()`, `screen_to_ground()`, `ground_to_screen()`, `visible_ground_area()` (aiming, rally point, command clicks; box and on-screen selection project units to the screen, so they work in any projection);
- the camera belongs to the view (`set_bounds()`).

`TopDownView` (`view/top_down/`) is the only implementation: visuals are Node2D children of their entities (`view/top_down/visuals/*_visual.gd`), `CameraRig` follows the player, plus the command overlay (selection rings, order markers) and the F12 debug overlay. Looks that every view needs are data, not drawing code: `UnitStats.hull_shape` / `top_part`, `Block.style`, `TerrainType.color` / `pattern`. Levels are authored top-down in the editor (`@tool` entities use the top-down factory there).

**Relief.** Both playable maps have altitude: `HeightFeature` nodes (hill, ridge, mesa, crater, ramp) build the map's `Heightfield`, with bent, noisy, point-symmetric shapes; a map without any (tutorial, test arena) is flat. What it does:

- **Cliffs:** ground steeper than `Heightfield.CLIFF_SLOPE` (1.2), and pockets it closes off, can't be driven on (collider and navmesh holes); it is drawn as pale rock with a lit lip and a black foot, from the same mask.
- **Slopes:** above `CLIMB_SLOPE` (0.45) climbing gets much slower, down to 30% just below the cliff limit; contrast and scree grow with the slope, and the minimap shows climbs in amber. Descending is a little faster; fastest routes prefer level ground. A Foundry or structure needs flat ground.
- **Fire and sight:** the ground stops direct shots and hides what is behind it, from the AI and the fog of war too. Lobbed shells (mortar, artillery) fly over; their splash and mines ignore height.
- **High ground:** +20% shot range at 100 px above the target, +25% sight (`Terrain.range_bonus`, `sight_bonus`). The HUD shows your altitude.

The view and the minimap draw it (`view/top_down/shaders/relief.gdshader`), and swamp and rubble edges blend into it. Relief comes from `tools/gen_map_01.py` (only the `Heights` node of The Crossing) and `tools/gen_map_02.py` (all of Shattered Basin).

**Game art** (`assets/gfx/`, generated, never edit the PNGs): pixel art drawn by code from part lists by the graphics skill (`.claude/skills/graphics/`, tool `sf.py`). To design a unit, use the Art module of BZTOP Studio (see Tools), or `workbench.py` of the skill for single pictures. `screens.py` of the same skill (Art module, Screens) shows the HUD, menus, maps and fights of the real game, now and before. `python tools/export_graphics.py` (needs numpy, scipy, pillow, shapely 2.1+) rewrites all of it: a sheet per unit, building and shot with one frame per heading, in both team colours, fine / hurt (60% health) / critical (30%), with glow sheets and a JSON of fan and headlight positions; effects; phosphor unit icons; and the ground, rock, terrain and scorch tiles (these last have no design in the skill and are provisional). The art is 640x360 pixels over the 1152x648 layout (one art pixel = 1.8 px); sprites are never rotated by the engine. `SpriteCatalog` finds the files (`ART_NAMES` maps the stats file names that differ).

**Team colours.** Sprites are exported once, in a `template` look whose team paint uses marker colours (`sfgfx/palette.py` `KEY_*`); `view/top_down/shaders/team_paint.gdshader` swaps them for the team's paint, built from one colour by `TeamPalette` (`core/team_palette.gd`; blue and red keep their exact hand-picked ramps). `Team.paint_colors` holds each team's colour and `SpriteCatalog.team_material(team)` the material; units and buildings apply it. `Team.color_of` is a light shade of the team paint, so markers, bars and the minimap follow it. **Picking:** Settings → Team colour (presets, plus a hue slider; saved as `gameplay/team/player_color`); `Team.apply_match_colors()` gives the other side a contrasting colour (`TeamPalette.opponent_for`) and online, both players send their pick when they connect and the host settles both colours at the start (the host keeps theirs; the guest's is replaced by a contrasting one if the two look alike), see `NetSession.match_colors_for`; `--net-color=#hex` sets a test game's colour. A change in the pause menu applies at once. The web build runs the shader (checked in a browser). Skirmish setup (colour per AI side) is not built; there is no such screen yet.

**Input grab on the web** (`ui/web_grab.gd`, `ui/web_grab.js`): command mode is Ctrl and forward is W, so in a browser a match goes fullscreen, locks the keyboard (Ctrl+W, Ctrl+T... reach the game) and locks the mouse, with a software cursor drawn by the script; the engine receives ordinary mouse events, so no game code knows about it. Pausing frees the mouse; losing the grab (holding Esc, another window) pauses. Browsers grant it on a click or a key only. **Keyboard lock exists only in Chromium browsers**: elsewhere Ctrl+W still asks before leaving. Settings → Fullscreen and input grab turns it off. Why and how to test it: `kb/decisions/2026-12-27-web-input-grab.md`, `kb/howto/test-web-input-grab.md`.

**Screen effects** (`view/screen/`): Tired Tube over the top-down view, Bad Feed on a lost unit or building or a badly hit player; Settings > Screen effects turns them off.

The mode is the project setting `gameplay/view/mode` (`WorldView.Mode`: TOP_DOWN, ISOMETRIC, THREE_D); unimplemented modes fall back to top-down with a warning. **Adding a mode** = one new `WorldView` subclass (its factory, effects, camera and the four conversions) plus a branch in `WorldView.create()`. An isometric view would draw visuals at projected positions with depth sorting; a 3D view would mirror entities as Node3Ds over the plane and raycast the mouse onto it. HUD and minimap already work through the view. **A 3D view was tried and shelved** (Dec 2026, looked too 3D from behind the tank): the code and a write-up are on branch `iter-42-single-view`, `docs/experiments/single-view-3d/README.md`. The `world_view` test suite fails if a script outside `view/` and `ui/` gets a `_draw()` or reads the mouse in canvas space.

### Tools

`.claude/skills/studio/` is a local page to work with the agents of the project (`python3 .claude/skills/studio/scripts/studio.py page`). `studio.py` serves it, `agents.py` runs one Claude Code conversation per file in `.claude/agents/` (the files in its subfolders are the team of one agent, see `team.py`), and `rules.py` decides what waits for the owner. The middle of the page is a module: the folder `module/` of a skill, with `module.py` (data, in a process of its own) and `page.js` (what it shows). The module calls the same code as the skill's command line tool, so an agent and the owner see the same thing. Tools that need the game (`balance`, `analysis`, `campaign`, `levels`, `sound`, `playtest`) run a copy of the working tree in `~/.cache/bztop-balance/` (`game.py`). How to add a module: `.claude/skills/studio/SKILL.md`.

### UI style
A salvage army's field console, built in code and restyled in one place: `HudTheme` (palette, fonts, buttons), `BracketStyleBox` (riveted bezel around a scanlined phosphor screen), `HudHeader` (amber stencil strip), `StatBar` (segmented gauge), `GaugeStack` (upright gauge of stacked pieces). Menus add `CrtOverlay`; keep it off the match view, where it would cost readability. Fonts are IBM Plex Mono and Plex Sans Condensed (`assets/fonts/`, SIL Open Font License).

### Modules
- `core/`: `EventBus` (only autoload, Observer), `Team`, `Layers`.
- `components/`: composable unit parts. `HoverMotor` is a pure movement model (`step()`).
- `controllers/`: Strategy pattern. A `Controller` fills an intent (move/aim/fire/boost); `PlayerController` reads input, `UnitAIController` runs an AI state machine. Any `Unit` can be driven by either. Controllers get the unit via `attach(unit)`, not `_ready()`.
- `ai/`: generic `StateMachine`/`State`, `AimMath` (target leading), `AIProfile` resources (`data/ai/*.tres`), and the unit states `idle → chase → attack (strafe, lead) → retreat`. AI perception is limited (`ai/vision.gd`): a view cone centred on the turret (`view_angle_deg`, `sight_range`), a small all-around `awareness_radius`, line of sight, and a `memory_duration` during which the unit searches the target's last known position.
- `units/`: `Unit` (CharacterBody2D) wires components to its controller. Its look comes from the view.
- `data/`: `UnitStats` and `WeaponData` scripts; unit `.tres` in `data/units/`, weapon `.tres` in `weapons/data/`. **Tune here, not in code.**
- `weapons/`: ray-cast `Projectile` (no tunnelling, never hits its shooter).
- `core/game_rules.gd`: match rules as project settings, e.g. `gameplay/rules/friendly_fire` (default **on**).
- **Settings**: `core/settings_store.gd` saves them. `core/key_bindings.gd` holds the keys the player can change; texts name a key with a token (`{order_hold}`) that `KeyBindings.fill()` replaces. `core/game_speed.gd` sets how fast a match runs: one slider for strategy modes (75%), one for endless (100%); online is always 100%.
- **Skirmish setup** (`ui/skirmish_page.gd`): map, difficulty, rules and colours before the match. The end screen (`ui/game_over_screen.gd`, `ui/match_summary.gd`, `ui/history_chart.gd`) shows army value over time and a table per unit type.
- **Directional damage**: `UnitStats.front_damage` / `rear_damage` multiply hits by the side they land on (`side_hit`). `ui/hit_marker.gd` shows where your tank was hit from.
- `systems/`: `UnitFactory` (the only place units are created; picks the controller: none / player / the unit's own AI script) and `Respawner`.
- `economy/`: `Economy` (per-team scrap bank, a node in the match scene, found via `Economy.of(tree)`), `ScrapPickup` (pieces on the ground, claimed by harvesters) and `ScrapField` (scrap areas). **Scrap is finite by design**: fields are stocked at match start and do not regrow (`regrow_interval` = 0 by default; a map may opt in). New scrap only enters the game from wrecks.
- `buildings/`: `Foundry`, the team's **mobile base**. It is a `Unit` (selected, ordered, seen and shot like one) with a mode: `PACKED` (a slow vehicle that does nothing else) → `DEPLOYING` (`deploy_time`, clears its footprint of allied units) → `DEPLOYED` (a building: scrap unloads at its `DropOff`, its `ProductionQueue` builds — paid when queued, built in order, refunded on cancel — and its `ServiceAura` repairs/rearms) → `PACKING` (`pack_time`). Maps start it packed (`start_deployed` off), so choosing where to deploy is the opening move; orders can be queued while packed and are built once deployed. `FoundryController`: Move = pack, drive, deploy on arrival; Hold = deploy here; Follow = pack and follow; Attack/Return ignored. Deploying needs firm, clear ground (`Placement`). While deployed it joins `NavRegion.OBSTACLE_GROUP`, and the navmesh is rebaked in the background (`NavRegion.request_rebake`). AI units target it after the units around it (it is also in the buildings group). The Red commander deploys its Foundry where it starts.
- **Factory** (`buildings/factory.tscn`): a second `MobileBuilding` built by the Foundry. It rolls out packed and deploys like the Foundry (`MobileBuilding` holds the pack/deploy logic, production and rally point; `MobileBuildingController` the orders), with no scrap drop-off or repair ring, and builds every combat tank. The Foundry only builds the basics (Harvester, Constructor, Factory), the Scout and the Sentry, so the early game is about expanding, scouting and defending until a Factory is up. Losing it costs the tech, not the match.
- **Tech tree**: `BuildableData.requires` names a structure the team must own (`TechTree.locked_by`; the queue refuses locked items with `"locked"`, the build panel shows "needs …"). The Constructor's **Tech Center** unlocks the Factory's Rocket and Assault Tanks.
- `data/buildables/*.tres`: what can be built (`BuildableData`: name, scene, cost, build time, AI profile). The Foundry's `buildables` list sets the menu order and hotkeys.
- Commanding: `SelectionManager` (selection + squads, no input code, unit-tested; `Squads` finds who stands together, keeps their numbers and the squads the player tied) and `ui/command_input.gd` (keys/mouse → selection and `Order`s). Orders (`ai/orders/`: Move, Attack, Follow, Hold, Return) are Command objects applied to a unit's `UnitAIController`, so the Commander AI can reuse them. `Formation` spreads group destinations. Units leash to their guard point/leader (`AIProfile.leash_radius`). Moves have a `MoveMode`: **RUSH** boosts along the fastest route (`TerrainRouter`, an A* grid built by `NavRegion` from the baked mesh, where each cell costs 1 / the terrain speed) and only shoots on the way; **SWEEP** takes the shortest route (navmesh, straight through slow terrain) and stops for enemies within its leash, resuming after each fight (`UnitAIController.resume_move`). Unarmed units always rush. Move goals snap onto the navmesh. Selected units show their route (blue = rush, amber = sweep). Every order is acknowledged (`Order.feedback()` → `CommandInput.acks` → `CommandOverlayVisual`): a fading arrow from each unit to what it was told to go to, follow or attack, a pulse on the followed/attacked unit, corner brackets for Hold, and the order's name; selected units keep a faint tether to their leader or ordered target. The Red commander sends waves in SWEEP and raids, repairs and returns in RUSH (`CommanderProfile.wave_move_mode` / `raid_move_mode`); Harvesters take the fastest route home. Each controller adapts orders through hooks (`after_move_state`, `guard_state`, `order_return`, `order_attack`): Harvesters move then harvest from there, park on Hold, escort on Follow, unload on Return and ignore Attack. Q selects armed units only; select Harvesters by click/box or control groups.
- Units: Light Tank (`units/tank.tscn`), Heavy Tank, Sentry, Artillery, Constructor, Gun Tower, **Scout** (fast, 950 px vision, light gun: a spotter), **Rocket Tank** (rockets, anti-armor) and **Assault Tank** (slow, 420 HP, armored, heavy cannon) are inherited scenes of the tank with their own stats/weapons. **Armor**: `UnitStats.armored` units (Heavy and Assault Tanks, Gun Tower, Tech Center, Foundry, Factory) take `WeaponData.armor_multiplier` times the damage (`damage_against`): rockets ×2.2, the Scout's gun ×0.5. Sentries use `data/ai/sentry_ai.tres` (`holds_position`: never chase, just turn and shoot).
- Artillery (`units/artillery.tscn`, `ArtilleryController`): lobbed shells (`WeaponData.lobbed`) land where aimed between `min_range` and the range, fly over walls and units (no collision in flight) and deal splash damage (half at the edge of `splash_radius`). Its own sight is short; it fires at anything its **team** sees within reach (fog of war), so it needs spotters. It stands still while firing and backs off when enemies get inside its minimum range. `Projectile.altitude()` gives views the arc height (top-down: a shadow and a lifted shell).
- Constructor (`units/constructor.tscn`, `ConstructorController`, `Builder` component): builds structures in the field with `BuildOrder`s (paid when given, refunded if another order replaces it). It drives next to the site, waits for it to clear and works for the structure's build time. Structures are `BuildableData` whose scene is a Unit that can't move (`is_mobile()` false: no drifting, no orders): the **Gun Tower** (heavy cannon + machine gun, sentry AI) and the **Scrap Silo** (a `DropOff`: Harvesters unload at the nearest Foundry or Silo, via `DropOff.nearest()`). Sites need `footprint_radius` px of firm, clear ground (`Builder.site_problem`, `world/placement.gd`). The player places them in `CommandInput` placement mode; the view draws the preview and the sites with progress. The Red commander builds a Constructor once it has a first wave's worth of units, then a Silo by a distant field on its side, the Tech Center once it has a Factory and has sent `tech_after_wave` waves, and Gun Towers after its first wave.
- Harvesters: `units/harvester.tscn` + `HarvesterController` (a `UnitAIController` with its own states `seek → return_cargo`). `CargoComponent` decides how scrap is collected: every unit carries what it drives over, up to its capacity (Harvesters 30, tanks 15), and unloads automatically next to its Foundry. Your tank can grab scrap, but Harvesters are the real economy. Destroyed units drop their `scrap_value` plus any cargo as scrap.
- **Sound** (`audio/`): no audio files; every effect is synthesized at start from a `SoundRecipe` (tone sweep plus filtered noise, envelope, beeps, crackle, loop) in `audio/sound_library.tres`, rendered once by `SoundSynth` into a 16-bit `AudioStreamWAV`. `AudioDirector` (in MatchSystems) turns game events into sound, so gameplay code never plays audio: weapons firing (`WeaponData.fire_sound`, through `WeaponComponent.fired`), explosions (`WorldView.effect()`), alerts, scrap coming in, getting in or out, the player being hit, and the player vehicle's engine hum (pitch follows speed). Positional sounds use a pool of `AudioStreamPlayer2D` voices on the SFX bus, with distance culling and a minimum interval per sound. Sound on/off in the pause menu (`audio/sound_on`). To tweak a sound, edit its recipe in the library.
- **On foot** (`systems/crew.gd`, `components/cockpit.gd`, `units/pilot.tscn`): crewed vehicles have a `Cockpit` (the Light Tank scene carries it, so every tank variant does; Constructor, Sentry and Gun Tower switch it off). Space gets out: a **Pilot** (small, slow, 40 HP, a long-range rifle weak against armor, `UnitStats.on_foot`) appears beside the vehicle, which stays EMPTY (no controller: it stops and waits). On foot, Space gets into the nearest empty vehicle in reach, **of any team**: an enemy one changes sides but stays **disguised** (`Unit.disguise_team`: it keeps its old colours, and that team's AI and commander ignore it, `Unit.passes_for`) until it damages one of theirs (`Unit.reveal`, "Cover blown!"). **Sniping**: a rifle shot (`WeaponData.snipes`) through a crewed vehicle's **hatch** (`Cockpit.hatch_offset`/`hatch_radius`, the light dot on the front of the hull) kills the crew whatever its health: the vehicle stops, EMPTY, ready to steal (`Cockpit.snipe`; the Red commander's squads drop it). Other hits only do the rifle's small damage. **Run over**: a vehicle moving at `Unit.RUN_OVER_SPEED` or more kills the enemy pilots it hits, and AI vehicles attacking a pilot drive straight at it instead of strafing. Getting in or out just moves the `PlayerController` from one body to another (`Crew.transfer`, Strategy), so camera, HUD and minimap follow `EventBus.player_unit_changed`; units following you switch to your new body. If your vehicle is destroyed you **eject** (thrown clear, invulnerable for 1.5 s). The player `Respawner` tracks your current body, so a new tank comes by itself only when the pilot dies. The view zooms in on foot. **A first-person view was tried and shelved** (Dec 2026: slow, and it broke the flow of the game): the code is on branch `first-person-view`, the reasons in `kb/decisions/2026-12-27-remove-first-person.md`. Only the player gets out for now (AI crews stay in). A pilot whose vehicle was destroyed or stolen can call a new tank at the base with Space after 15 s (`Respawner.recall`).
- Feedback flows through signals: `HealthComponent.damaged/died`, `WeaponComponent.fired`, and `EventBus.player_unit_changed` / `camera_shake_requested` for the camera and HUD.
- `world/`: `Ground` (the play area), `Block` (self-building obstacle: `ROCK` or map `BOUNDARY`), `nav_region` (bakes the navmesh at startup from the walls/rocks under it). The camera (smoothing + mouse look-ahead) is `view/top_down/camera_rig.gd`.
- Commander AI (`ai/commander/`): `CommanderAI` plays one team with the same tools as the player (Foundry `build_item()` + Orders, including BuildOrders for its Constructor; every `artillery_every`th combat unit is Artillery). Each `think_interval` it sends badly damaged units home for repair, defends its Foundry and harvesters, builds (Harvesters while scrap remains, Sentries posted in front of the base, then Light/Heavy tanks), and runs `Squad`s: growing attack waves (gather in front of the enemy base → fight nearby units, otherwise hit the Foundry → go home when broken) and small raids on the scrap the enemy harvests. Idle units regroup at the rally point. It builds a Scout early, then a Factory right after its harvesters and sentries (`factory_after_combat`, `desired_scouts`) and deploys it beside the Foundry; each order goes to a building that offers it (`_producer_for`), and unit rhythms (every Nth an Assault, Heavy, Rocket or Artillery) skip what is still locked. With the fields empty it builds Light Tanks rather than save up for what it can't afford. Tuning: `CommanderProfile` (`data/ai/commander_normal.tres`). **Difficulty** (pause menu, applies from the next match; setting `gameplay/rules/difficulty`): a `CommanderDifficulty` per level (`data/ai/difficulty_easy|normal|hard.tres`) adjusts that profile at match start: when the first wave comes, wave and raid sizes, how often raids come, how many harvesters contest the scrap, harvester escorts and reaction time. It never gives the AI free scrap. AI units target enemy units first and enemy buildings when no unit is in sight.
- HUD (`ui/hud/`): `Hud` lays out the panels with the shared `HudTheme` (style built in code; also used by the menus): `TopBar` (scrap on the map, units, time, speed; own scrap only when there is no production building), `TankPanel` (hull and ammo as upright `GaugeStack`s: `HullStack` plates, `AmmoStack` shells; cargo `StatBar`, hull points in the header, respawn countdown), `BuildPanel` (the team's scrap with its last change, build buttons + clickable queue, build/rally hotkeys), `SquadPanel` (a tile per kind of building, a card per squad, rows per unit over a selected card, the line with the keys, and the roll call beside the command map; drawn on a `HitCanvas`, which takes clicks only on the spots it names). Only interactive controls (buttons, icons, minimap) join `Hud.BLOCKING_GROUP`; `PlayerController` doesn't fire while the mouse is over one, and panel backgrounds let shots through. Unit names come from `UnitStats.display_name` / `short_name`..
- Alerts: `AlertMonitor` (rules: base/harvester under attack, base critical, harvester lost, unit ready; throttled) raises `EventBus.alert_raised`; `AlertFeed` and the `Minimap` (pings) display them. `AlertHistory` keeps them with their match time for the alert log (L, `AlertLogPanel`) and the red edge markers of fresh urgent alerts.
- Match: `MatchController` (a team loses with its last Foundry, `EventBus.match_ended`), `ui/pause_menu.gd`, `ui/game_over_screen.gd` (placeholder menus built in code by `MenuPanel`).
- `world/match_systems.tscn`: everything a map needs besides terrain (Economy, Selection, MatchController, unit/projectile layers, input, HUDs, menus; it creates the `WorldView` with the map limits). A map = ground + `Nav` (walls, obstacles, bases) + scrap fields + spawns + commander(s) + one MatchSystems instance. Maps are listed in `MapCatalog` (the first is the main scene). Shattered Basin is generated by `tools/gen_map_02.py` (point-symmetric, so both sides are equal: edit its lists and rerun). It is about 3.3× the area of The Crossing but has only about 1.3× the scrap: the big fields sit in the two passes and the central corridor, so scrap stays scarce and worth fighting over. The `game_rules` tests check the symmetry and that budget.
- `world/map_01.tscn`: 4000×2400, point-symmetric; contested scrap north/south of the centre (half in swamp), home fields near each base, steep ridges and two peaks forming chokepoints, a lake in the centre, plateaus with ramps overlooking the middle, rubble on the flanks.
- Scrap is finite: fields never regrow, so the map runs dry in a few minutes. Destroyed units drop their build cost as scrap (`UnitStats.scrap_value`, kept equal to the cost) times the **salvage multiplier** rule, plus any cargo they carried. The rule defaults to x1, so scrap is conserved; change it in Project Settings → `gameplay/rules/salvage_multiplier` or in the pause menu (0–200 %) and fighting becomes the income once the fields are empty. The top bar shows the scrap left on the map (`ON MAP`). When the map holds `starved_scrap_pieces` or fewer pieces, the Red commander attacks with smaller waves (`starved_wave_size`) to start the fights that produce wrecks, and its raids fall back to hunting harvesters.
- **Campaign** (`campaign/`, `tutorial/campaign_catalog.gd`): *First Contact*, four missions (`campaign/missions/*.tres`) against the alien **Brood**, on maps generated by `tools/gen_campaign_maps.py` (`world/campaign/`). The design is in [`design/campaign.md`](design/campaign.md). Missions are `TutorialMission`s with a `map`, an `outro`, and radio lines said when the player loses a unit (`losses`) or kills a named enemy (`kills`). The same `TutorialDirector` plays them (`campaign = true` on campaign maps). Campaign goals: `survive`, `destroyed_named`, `scrap_delivered`, `health_below`, `own_any`. Campaign actions: `spawn_wave`, `wake_spawners`, `spawn_pit`, `start_expansion`. A step can limit what the player may build from then on (`build`: names, `none` or `all`), so that no goal becomes impossible, and its marker can be a unit (`unit:Harvester`). Beside the steps a mission can have optional goals (`side_goals`: `SideGoal`, a step with `from_step`, `done_line` and `reward`) and radio lines set off by a place or by time (`radio_lines`: `RadioLine`); `TutorialDirector.say()` says one line after the other. Missions unlock in order. Losing the last Foundry shows MISSION FAILED (retry, main menu).
- **Endless** (`endless/`, ENDLESS in the main menu): the endless siege, designed in [`design/endless.md`](design/endless.md).
  - `RunState` holds the run (seed, depth, waves sent and wiped out, kills) in a static, so it survives scene changes. `RunState.start()` begins a run. The best run is saved (`gameplay/endless/best_waves`, `best_sector`).
  - Every sector is `endless/sector.tscn`. Its first child, `SectorBuilder`, fills the scene in `_enter_tree()` from `SectorLayout.generate(seed, depth)`, before anything else enters. It sets the ground size and `Ground.noise_seed`, and adds the relief, terrain, walls, scrap fields, Brood pits and the markers: `Entry`, `Exit`, `Maw*` where waves come in, and `Expand*` where new pits grow. Generated nodes are owned by the scene root, because `Ground` only reads its own scene's `HeightFeature`s.
  - `SectorLayout` is pure and deterministic. It first lays a wall of ridges across the sector with one or two gaps (the chokepoints): the entry, the home fields and the flank Maw are on the base side; the front Maws, pits, Expand markers and the exit beyond it. Corridors run from the entry through each gap's throat to the targets beyond, and from the entry to the flank Maw; it keeps them clear of steep landforms and lakes, keeps the ground round the fields, pits and Expand markers open, then builds the real `Heightfield` and drops landforms (other landforms before wall pieces) until no checked point is blocked. Open key points are connected, because the height field blocks cut-off pockets.
  - `SiegeDirector` sends the waves (tuning in `SiegeProfile`, `data/endless/siege_normal.tres`). Waves are priced in scrap value, which their wrecks drop, so income stays tied to fighting. It also arms the pits, sends Gorgers and runs a `BroodExpansion`.
  - `LiftPoint` (at the `Exit` marker) opens after `sector_quota` waves. A packed Foundry in its ring starts a lift-off; at zero `RunState.pack_up()` stores the Blue mobile units in the ring (scene, health) and the bank, and `next_sector()` reloads `sector.tscn` one depth deeper. `SectorBuilder._arrive()` spawns them at the new entry. Its ring is drawn by `LiftPointVisual`.
  - Every `upgrade_every` waves wiped out, `RunState` owes a pick: `UpgradePanel` offers 3 `RunUpgrade`s (`data/endless/upgrades/`), and `UpgradeApplier` fits the picks to every Blue unit, building and Respawner, present and future, through multipliers on `WeaponComponent`, `Unit`, `ProductionQueue` and `Respawner`.
  - Online co-op: `NetSession.mode` COOP makes the guest Blue (`guest_team()`). `NetSession._load_sector` loads each sector on both games from the run seed and depth (the guest mirrors the run with `RunState.follow`); the host sends the run state 4 times a second (`NetSync._run_data` / `receive_run`), and run alerts go to both (`NetSync.alert_team`). Test helper: `--net-host=DIR --net-endless=SEED`.
  - `SectorModifier` gives every sector after the first a twist, chosen by the run seed. Every `special_every`th wave is a special one (`SiegeProfile`, `SiegeDirector`).
  - There is no Hive Core in endless sectors, so the run ends only when Blue loses its last Foundry: `RunOverScreen` (OVERRUN) shows the run, and `GameOverScreen` stands aside.
- **The Brood** (`units/brood/`): a scripted, static enemy with no commander.
  - Units: Skitter, Stalker, Brute and Gorger. Their stats are in `data/units/`, their weapons are `bite`, `acid_spit` and `scythes`, and their AI profiles are `brood_melee` and `brood_spitter`.
  - The **Spawning Pit** and the **Hive Core** each carry a `BroodSpawner`, which sends waves at a target, keeps at most `cap` alive, and sleeps until a step wakes it. The Hive Core is a Foundry variant, so the Brood lose when it dies.
  - `BroodExpansion` grows new pits at `Expand*` markers.
  - Gorgers harvest like Harvesters and unload into pits and the Hive (a `DropOff` on Brood buildings). A pit stores what it is fed and, after a gestation, hatches a Skitter per `scrap_per_skitter`, at most `fed_cap` alive.
  - Weapons can **wind up** (`WeaponData.windup`). The unit flashes before the shot leaves; the Skitter bite uses it.
  - [`design/factions.md`](design/factions.md) holds the faction plans and what was decided about the Brood's look.
- Onboarding & clarity: the **tutorial** (`tutorial/`, TUTORIAL in the main menu) replaces in-match tips: missions (`TutorialMission` .tres, steps `TutorialStep`) played on `world/tutorial_map.tscn` by the `TutorialDirector`, which runs each step's action (`TutorialActions`: spawn target hulls, grant scrap) and advances when its goal holds (`TutorialChecks`: reach a marker, destroy targets, deploy, build, carry scrap...). Four missions: Basic Training (drive, shoot, mortar, mines), Base and Scrap (deploy, Harvester, carry scrap), Command (Factory, tanks, Q/F/H/G orders, a raid, Constructor and Gun Tower), Pilot (get out, steal a tank, destroy the enemy Foundry); in the tutorial the mission, not the match, decides when it's over. `TutorialPanel` (HUD) shows the step and keys, `CommandOverlayVisual` the amber OBJECTIVE marker, `MissionCompleteScreen` next / replay / main menu; progress is saved (`gameplay/tutorial_done`). Foundries are labelled YOUR/ENEMY FOUNDRY, and their rings UNLOAD SCRAP and REPAIR + REARM; scrap fields are labelled. Shots are tinted by team colour, map-edge walls (`Block.Style.BOUNDARY`) are dark and striped, rocks are brown and bevelled, units draw above buildings. `AlertMonitor` also warns when 100+ scrap sits unspent with an idle Foundry.
- Terrain (`world/terrain/`, `data/terrain/*.tres`): a `TerrainType` resource defines a kind of ground — speed multiplier, spread penalty for shots fired from it (negative = steadier), shot range and AI sight multipliers, and passability (`OPEN`, `BLOCKS_MOVEMENT` = water: shots and sight pass over, `BLOCKS_ALL` = mountains). `TerrainZone` paints one type as a polygon (altitude is separate, see Relief); blocking zones build their own collider (`Layers.WORLD` or `Layers.WATER`) and must sit under `Nav` so paths avoid them. `Terrain.at(tree, point)` returns the ground at a point; each `Unit` applies it every frame to its `HoverMotor` and weapons. The HUD shows the terrain under your tank; the minimap draws the zones.

| Terrain | Speed | Spread of shots fired from it | Other |
|---|---|---|---|
| Rubble | 75% | +4° | |
| Swamp | 50% | +7° | AI sight −15% |
| Lake | impassable | | shots and sight pass over |
| Mountains | impassable | | blocks shots and sight |
- Fog of war (`systems/visibility.gd`, `systems/fog_grid.gd`; rule `gameplay/rules/fog_of_war`, default **on**, toggle in the pause menu): `Visibility` keeps one `FogGrid` per team (50 px cells: unseen / explored / visible), refreshed about 4 times a second per team from every unit's `UnitStats.vision_radius` (times the ground's sight multiplier, and higher units see further) and every Foundry's `vision_radius`. Sight is ray-cast and stops at rocks, mountains and rises of the ground. Gameplay side: the Red commander only reacts to Blue units its team can see, and you can't select or target enemies hidden in the fog. Unit AI keeps its own cone perception (`ai/vision.gd`). Presentation side: `TopDownView` hides hidden enemy units, shots, explosions and scrap, draws the fog (`FogVisual`, from a `FogTexture` that the minimap shares) and keeps an enemy Foundry shown once found.
- `tests/`: `McpTestSuite` suites (files need `@tool`), run with `tools/run_tests.sh` (headless, in parallel; CI runs it before every build) or godot-ai `test_run`.

## Conventions
- Every exported property, constant, signal and important variable has a `##` doc comment on the line above it; these show up as tooltips in the Godot Inspector.

## Tuning the feel (`data/units/light_tank.tres`)
- `acceleration`: lower = more slide when changing direction.
- `glide_drag`: lower = longer glide after releasing keys.
- `boost_multiplier`, `max_speed`, `turret_turn_speed`.
- The camera look-ahead is set on the `Camera` node in the arena (`look_ahead`, `max_look_ahead`, `follow_speed`).

## Status

**Done:**
- The feel: hover movement, turret aim and camera.
- Combat: weapons, projectiles, health, ammo, respawn and hit feedback.
- Enemy tank AI: an FSM with navigation.
- Economy: scrap, Harvesters and the Foundry deposit.
- Production: the Foundry and Factory build queues, the tech tree and the Constructor.
- Commanding: selection, orders (the Command pattern) and squads.
- The Commander AI, with three difficulties, and win/lose on both maps.
- Terrain and relief.
- Fog of war.
- Getting out and on foot, sniping and stealing vehicles.
- Pixel art drawn by code, team colours and the colour picker.
- Synthesized sound.
- The tutorial.
- Online 1v1 (experimental).
- Campaign 1, *First Contact*, against the Brood.
- Endless siege, solo or online co-op: generated sectors with chokepoints, a Lift Point to move on with what fits in its ring, and run upgrades.

**Next:**
- The second human faction and its campaign (see [`design/factions.md`](design/factions.md)).
- An internet playtest of online 1v1.
- A playtest by hand of the 2026-12-27 balance.
- The rest of the list: [`TODO.md`](../TODO.md).

## Online 1v1 (experimental)

Main menu > ONLINE 1v1: two players connect peer to peer over WebRTC (no
game server; a public STUN server helps find a route through home routers).
The host presses HOST A GAME and sends the code to the other player through
any chat app; the guest pastes it under JOIN A GAME and sends back the reply
code; the host pastes that and both games connect. The host plays Blue and
picks the map; the guest plays Red. Code in `net/`; desktop WebRTC comes from
the `addons/webrtc_native` extension (Linux, Windows x86_64, macOS).
The host's game runs the match and the guest's game shows it (`net/net_sync.gd`):
the host sends every unit, scrap piece and mine as it appears and disappears,
their state 20 times a second, and every shot, effect and camera shake; the
guest's copies glide to that state and never simulate on their own (look for
`NetSession.is_guest`). The guest's input goes to the host every frame and
drives its Red tank there (`NetPlayerController`; Space, N and M too). Red's AI
commander is removed. The guest runs its base too: its orders (move, attack,
follow, hold, return, deploy, Constructor jobs) and build menu actions (build,
cancel, rally point) go to the host (`NetSync.send_order` / `send_base`), which
sends back the build queues and the match stats.

Testing two games on one machine: launch one with
`godot --path . -- --net-host=DIR [--net-start=res://world/map_02.tscn]`
(or `--net-endless=SEED` for an endless co-op run) and another with
`godot --path . -- --net-join=DIR`; they swap codes through files in DIR, and
each writes what it sees to DIR/sync_host.txt / sync_guest.txt (and the run to
run_host.txt / run_guest.txt; see `net/net_autoconnect.gd`). Running both under `Xvfb :99` with
`--rendering-driver opengl3` keeps them off your desktop.
