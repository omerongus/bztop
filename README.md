# SCRAPFRONT (working title)

Hovertank action-RTS in Godot 4.7 (GDScript). Original IP: own names, units and lore. Shown top-down for now; the code keeps simulation and presentation apart so an isometric or 3D view (or a player option between them) can be added later — see *Presentation* below.

## Run
Open the project in Godot 4.7 and press F5 (main scene: `world/map_01.tscn`). Your Foundry starts **packed**: select it and press H to deploy it (or E to drive it somewhere and deploy there). Destroy the Red Foundry to win; lose yours and you lose. `world/test_arena.tscn` is a small sandbox for tuning (no commander, Foundries start deployed).

## Controls
| Action | Input |
|---|---|
| Move (screen directions) | W A S D |
| Aim turret | Mouse |
| Boost | Shift |
| Fire cannon / machine gun | LMB / RMB |
| Get out of your vehicle / get into an empty one nearby (any team: steal sniped vehicles) | Space |
| On foot: first-person view on/off (mouse looks, WASD walks relative to the view) | Y |
| Build at the building shown in the build panel — Foundry: Harvester / Scout / Sentry / Constructor / Factory; Factory: Light Tank / Heavy Tank / Artillery / Rocket Tank / Assault Tank | 1 – 5 |
| Switch the build panel between your Foundry and Factory (or click its tab, or select the building) | Tab |
| Cancel last build order (full refund) | X |
| Move your Foundry's rally point (where new units gather) to the cursor | R |
| **Commanding (any time)** | |
| Select your combat units near you (tap again: wider, then all) | Q |
| Order at cursor: move there / attack the enemy unit or building under it | E |
| Follow me / Hold position / Return to base | F / H / G |
| Switch move mode: **Sweep** (shortest route, fights what it meets) / **Rush** (boost, fastest route around slow terrain, never stops) — hold Alt to use the other mode for one order | V |
| **Foundry** (select it: Ctrl+click it or its roster button) | E = pack up, drive to the cursor and deploy there · H = deploy here |
| **Constructor** selected: place a Gun Tower / Scrap Silo / Tech Center | Z / C / T, then LMB or E on the spot (Shift keeps placing; RMB / Esc cancels) |
| Clear selection | Esc |
| Pause menu (resume, restart, rules, fog of war, tips, quit) | P, or Esc with nothing selected |
| Recall / assign control group | F1–F8 / Ctrl+F1–F8 |
| **HUD (mouse)**: clicking a panel never fires your weapons | |
| Build / cancel an order | Click a build button / click an order in the queue |
| Select one unit of the selection / drop it | Click / Shift+click its icon |
| **Remote selection**: all units of a type, anywhere | Click its button in the army roster (bottom centre; Shift adds) |
| **Remote selection**: units in an area | Click (around a spot) or drag (box) on the minimap; Shift adds |
| All units of a type on screen | Ctrl + double-click one of them |
| Collapse / expand the build buttons | B |
| Recall / assign control group | Click / Ctrl+click F1–F8 in the selection panel |
| Order the selection to a map position | Right-click the minimap |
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

The mode is the project setting `gameplay/view/mode` (`WorldView.Mode`: TOP_DOWN, ISOMETRIC, THREE_D); unimplemented modes fall back to top-down with a warning. **Adding a mode** = one new `WorldView` subclass (its factory, effects, camera and the four conversions) plus a branch in `WorldView.create()`. An isometric view would draw visuals at projected positions with depth sorting; a 3D view would mirror entities as Node3Ds over the plane and raycast the mouse onto it. HUD and minimap already work through the view. The `world_view` test suite fails if a script outside `view/` and `ui/` gets a `_draw()` or reads the mouse in canvas space.

### Modules
- `core/`: `EventBus` (only autoload, Observer), `Team`, `Layers`.
- `components/`: composable unit parts. `HoverMotor` is a pure movement model (`step()`).
- `controllers/`: Strategy pattern. A `Controller` fills an intent (move/aim/fire/boost); `PlayerController` reads input, `UnitAIController` runs an AI state machine. Any `Unit` can be driven by either. Controllers get the unit via `attach(unit)`, not `_ready()`.
- `ai/`: generic `StateMachine`/`State`, `AimMath` (target leading), `AIProfile` resources (`data/ai/*.tres`), and the unit states `idle → chase → attack (strafe, lead) → retreat`. AI perception is limited (`ai/vision.gd`): a view cone centred on the turret (`view_angle_deg`, `sight_range`), a small all-around `awareness_radius`, line of sight, and a `memory_duration` during which the unit searches the target's last known position.
- `units/`: `Unit` (CharacterBody2D) wires components to its controller. Its look comes from the view.
- `data/`: `UnitStats` and `WeaponData` scripts; unit `.tres` in `data/units/`, weapon `.tres` in `weapons/data/`. **Tune here, not in code.**
- `weapons/`: ray-cast `Projectile` (no tunnelling, never hits its shooter).
- `core/game_rules.gd`: match rules as project settings, e.g. `gameplay/rules/friendly_fire` (default **on**).
- `systems/`: `UnitFactory` (the only place units are created; picks the controller: none / player / the unit's own AI script) and `Respawner`.
- `economy/`: `Economy` (per-team scrap bank, a node in the match scene, found via `Economy.of(tree)`), `ScrapPickup` (pieces on the ground, claimed by harvesters) and `ScrapField` (scrap areas). **Scrap is finite by design**: fields are stocked at match start and do not regrow (`regrow_interval` = 0 by default; a map may opt in). New scrap only enters the game from wrecks.
- `buildings/`: `Foundry`, the team's **mobile base**. It is a `Unit` (selected, ordered, seen and shot like one) with a mode: `PACKED` (a slow vehicle that does nothing else) → `DEPLOYING` (`deploy_time`, clears its footprint of allied units) → `DEPLOYED` (a building: scrap unloads at its `DropOff`, its `ProductionQueue` builds — paid when queued, built in order, refunded on cancel — and its `ServiceAura` repairs/rearms) → `PACKING` (`pack_time`). Maps start it packed (`start_deployed` off), so choosing where to deploy is the opening move; orders can be queued while packed and are built once deployed. `FoundryController`: Move = pack, drive, deploy on arrival; Hold = deploy here; Follow = pack and follow; Attack/Return ignored. Deploying needs firm, clear ground (`Placement`). While deployed it joins `NavRegion.OBSTACLE_GROUP`, and the navmesh is rebaked in the background (`NavRegion.request_rebake`). AI units target it after the units around it (it is also in the buildings group). The Red commander deploys its Foundry where it starts.
- **Factory** (`buildings/factory.tscn`): a second `MobileBuilding` built by the Foundry. It rolls out packed and deploys like the Foundry (`MobileBuilding` holds the pack/deploy logic, production and rally point; `MobileBuildingController` the orders), with no scrap drop-off or repair ring, and builds every combat tank. The Foundry only builds the basics (Harvester, Constructor, Factory), the Scout and the Sentry, so the early game is about expanding, scouting and defending until a Factory is up. Losing it costs the tech, not the match.
- **Tech tree**: `BuildableData.requires` names a structure the team must own (`TechTree.locked_by`; the queue refuses locked items with `"locked"`, the build panel shows "needs …"). The Constructor's **Tech Center** unlocks the Factory's Rocket and Assault Tanks.
- `data/buildables/*.tres`: what can be built (`BuildableData`: name, scene, cost, build time, AI profile). The Foundry's `buildables` list sets the menu order and hotkeys.
- Commanding: `SelectionManager` (selection + control groups, no input code, unit-tested) and `ui/command_input.gd` (keys/mouse → selection and `Order`s). Orders (`ai/orders/`: Move, Attack, Follow, Hold, Return) are Command objects applied to a unit's `UnitAIController`, so the Commander AI can reuse them. `Formation` spreads group destinations. Units leash to their guard point/leader (`AIProfile.leash_radius`). Moves have a `MoveMode`: **RUSH** boosts along the fastest route (`TerrainRouter`, an A* grid built by `NavRegion` from the baked mesh, where each cell costs 1 / the terrain speed) and only shoots on the way; **SWEEP** takes the shortest route (navmesh, straight through slow terrain) and stops for enemies within its leash, resuming after each fight (`UnitAIController.resume_move`). Unarmed units always rush. Move goals snap onto the navmesh. Selected units show their route (blue = rush, amber = sweep). Every order is acknowledged (`Order.feedback()` → `CommandInput.acks` → `CommandOverlayVisual`): a fading arrow from each unit to what it was told to go to, follow or attack, a pulse on the followed/attacked unit, corner brackets for Hold, and the order's name; selected units keep a faint tether to their leader or ordered target. The Red commander sends waves in SWEEP and raids, repairs and returns in RUSH (`CommanderProfile.wave_move_mode` / `raid_move_mode`); Harvesters take the fastest route home. Each controller adapts orders through hooks (`after_move_state`, `guard_state`, `order_return`, `order_attack`): Harvesters move then harvest from there, park on Hold, escort on Follow, unload on Return and ignore Attack. Q selects armed units only; select Harvesters by click/box or control groups.
- Units: Light Tank (`units/tank.tscn`), Heavy Tank, Sentry, Artillery, Constructor, Gun Tower, **Scout** (fast, 950 px vision, light gun: a spotter), **Rocket Tank** (rockets, anti-armor) and **Assault Tank** (slow, 420 HP, armored, heavy cannon) are inherited scenes of the tank with their own stats/weapons. **Armor**: `UnitStats.armored` units (Heavy and Assault Tanks, Gun Tower, Tech Center, Foundry, Factory) take `WeaponData.armor_multiplier` times the damage (`damage_against`): rockets ×2.2, the Scout's gun ×0.5. Sentries use `data/ai/sentry_ai.tres` (`holds_position`: never chase, just turn and shoot).
- Artillery (`units/artillery.tscn`, `ArtilleryController`): lobbed shells (`WeaponData.lobbed`) land where aimed between `min_range` and the range, fly over walls and units (no collision in flight) and deal splash damage (half at the edge of `splash_radius`). Its own sight is short; it fires at anything its **team** sees within reach (fog of war), so it needs spotters. It stands still while firing and backs off when enemies get inside its minimum range. `Projectile.altitude()` gives views the arc height (top-down: a shadow and a lifted shell).
- Constructor (`units/constructor.tscn`, `ConstructorController`, `Builder` component): builds structures in the field with `BuildOrder`s (paid when given, refunded if another order replaces it). It drives next to the site, waits for it to clear and works for the structure's build time. Structures are `BuildableData` whose scene is a Unit that can't move (`is_mobile()` false: no drifting, no orders): the **Gun Tower** (heavy cannon + machine gun, sentry AI) and the **Scrap Silo** (a `DropOff`: Harvesters unload at the nearest Foundry or Silo, via `DropOff.nearest()`). Sites need `footprint_radius` px of firm, clear ground (`Builder.site_problem`, `world/placement.gd`). The player places them in `CommandInput` placement mode; the view draws the preview and the sites with progress. The Red commander builds a Constructor once it has a first wave's worth of units, then a Silo by a distant field on its side, the Tech Center once it has a Factory and has sent `tech_after_wave` waves, and Gun Towers after its first wave.
- Harvesters: `units/harvester.tscn` + `HarvesterController` (a `UnitAIController` with its own states `seek → return_cargo`). `CargoComponent` decides how scrap is collected: every unit carries what it drives over, up to its capacity (Harvesters 30, tanks 15), and unloads automatically next to its Foundry. Your tank can grab scrap, but Harvesters are the real economy. Destroyed units drop their `scrap_value` plus any cargo as scrap.
- **On foot** (`systems/crew.gd`, `components/cockpit.gd`, `units/pilot.tscn`): crewed vehicles have a `Cockpit` (the Light Tank scene carries it, so every tank variant does; Constructor, Sentry and Gun Tower switch it off). Space gets out: a **Pilot** (small, slow, 40 HP, a long-range rifle weak against armor, `UnitStats.on_foot`) appears beside the vehicle, which stays EMPTY (no controller: it stops and waits). On foot, Space gets into the nearest empty vehicle in reach, **of any team**: an enemy one changes sides but stays **disguised** (`Unit.disguise_team`: it keeps its old colours, and that team's AI and commander ignore it, `Unit.passes_for`) until it damages one of theirs (`Unit.reveal`, "Cover blown!"). **Sniping**: a rifle shot (`WeaponData.snipes`) through a crewed vehicle's **hatch** (`Cockpit.hatch_offset`/`hatch_radius`, the light dot on the front of the hull, a glowing dome in first person) kills the crew whatever its health: the vehicle stops, EMPTY, ready to steal (`Cockpit.snipe`; the Red commander's squads drop it). Other hits only do the rifle's small damage. **Run over**: a vehicle moving at `Unit.RUN_OVER_SPEED` or more kills the enemy pilots it hits, and AI vehicles attacking a pilot drive straight at it instead of strafing. Getting in or out just moves the `PlayerController` from one body to another (`Crew.transfer`, Strategy), so camera, HUD and minimap follow `EventBus.player_unit_changed`; units following you switch to your new body. If your vehicle is destroyed you **eject** (thrown clear, invulnerable for 1.5 s). The player `Respawner` tracks your current body, so a new tank comes only when the pilot dies. **First person** (`view/first_person/`): on foot, `FirstPersonView` (a CanvasLayer between the 2D world and the HUD) mirrors the 2D simulation into a 3D SubViewport every frame: units, buildings, rocks, terrain zones (mountains extruded), scrap and shots become placeholder proxies (`FirstPersonProxies`), at `SCALE` 0.1 m per px, ground (x, y) to 3D (x, 0, y); explosions come through `WorldView.effect()`; fog of war hides what your team can't see. The mouse is captured and turns the view; `PlayerController` walks relative to it and `WorldView.mouse_on_ground()` returns the point under the crosshair, so aiming and the E order work unchanged. Y switches back to the top-down view (which also zooms in on foot). The simulation and HUD are unchanged. Only the player gets out for now (AI crews stay in).
- Feedback flows through signals: `HealthComponent.damaged/died`, `WeaponComponent.fired`, and `EventBus.player_unit_changed` / `camera_shake_requested` for the camera and HUD.
- `world/`: `Ground` (the play area), `Block` (self-building obstacle: `ROCK` or map `BOUNDARY`), `nav_region` (bakes the navmesh at startup from the walls/rocks under it). The camera (smoothing + mouse look-ahead) is `view/top_down/camera_rig.gd`.
- Commander AI (`ai/commander/`): `CommanderAI` plays one team with the same tools as the player (Foundry `build_item()` + Orders, including BuildOrders for its Constructor; every `artillery_every`th combat unit is Artillery). Each `think_interval` it sends badly damaged units home for repair, defends its Foundry and harvesters, builds (Harvesters while scrap remains, Sentries posted in front of the base, then Light/Heavy tanks), and runs `Squad`s: growing attack waves (gather in front of the enemy base → fight nearby units, otherwise hit the Foundry → go home when broken) and small raids on the scrap the enemy harvests. Idle units regroup at the rally point. It builds a Scout early, then a Factory right after its harvesters and sentries (`factory_after_combat`, `desired_scouts`) and deploys it beside the Foundry; each order goes to a building that offers it (`_producer_for`), and unit rhythms (every Nth an Assault, Heavy, Rocket or Artillery) skip what is still locked. With the fields empty it builds Light Tanks rather than save up for what it can't afford. Tuning: `CommanderProfile` (`data/ai/commander_normal.tres`). AI units target enemy units first and enemy buildings when no unit is in sight.
- HUD (`ui/hud/`): `Hud` lays out the panels with the shared `HudTheme` (placeholder style in code; also used by the menus): `TopBar` (scrap, units, time, speed), `TankPanel` (hull/ammo/cargo/reload `StatBar`s, respawn countdown), `BuildPanel` (build buttons + clickable queue, build/rally hotkeys), `SelectionPanel` (army roster by type, control groups, `UnitIcon`s, order hints). Only interactive controls (buttons, icons, minimap) join `Hud.BLOCKING_GROUP`; `PlayerController` doesn't fire while the mouse is over one, and panel backgrounds let shots through. Unit names come from `UnitStats.display_name` / `short_name`. Plan for the rest: issue #15.
- Alerts: `AlertMonitor` (rules: base/harvester under attack, base critical, harvester lost, unit ready; throttled) raises `EventBus.alert_raised`; `AlertFeed` and the `Minimap` (pings) display them.
- Match: `MatchController` (a team loses with its last Foundry, `EventBus.match_ended`), `ui/pause_menu.gd`, `ui/game_over_screen.gd` (placeholder menus built in code by `MenuPanel`).
- `world/match_systems.tscn`: everything a map needs besides terrain (Economy, Selection, MatchController, unit/projectile layers, input, HUDs, menus; it creates the `WorldView` with the map limits). A map = ground + `Nav` (walls, obstacles, bases) + scrap fields + spawns + commander(s) + one MatchSystems instance.
- `world/map_01.tscn`: 4000×2400, point-symmetric; contested scrap north/south of the centre (half in swamp), home fields near each base, ridges and two mountain ranges forming chokepoints, a lake in the centre, high ground overlooking the middle, rubble on the flanks.
- Scrap is finite: fields never regrow, so the map runs dry in a few minutes. Destroyed units drop their build cost as scrap (`UnitStats.scrap_value`, kept equal to the cost) times the **salvage multiplier** rule, plus any cargo they carried. The rule defaults to x1, so scrap is conserved; change it in Project Settings → `gameplay/rules/salvage_multiplier` or in the pause menu (0–200 %) and fighting becomes the income once the fields are empty. The top bar shows the scrap left on the map (`ON MAP`). When the map holds `starved_scrap_pieces` or fewer pieces, the Red commander attacks with smaller waves (`starved_wave_size`) to start the fights that produce wrecks, and its raids fall back to hunting harvesters.
- Onboarding & clarity: `TipsPanel` (ui/hud) coaches the first minutes, one tip at a time, each advancing when the player does it (unload scrap, queue a build, select units) or after a timeout; toggle it in the pause menu (`gameplay/ui/show_tips`). Foundries are labelled YOUR/ENEMY FOUNDRY, and their rings UNLOAD SCRAP and REPAIR + REARM; scrap fields are labelled. Shots are tinted by team colour, map-edge walls (`Block.Style.BOUNDARY`) are dark and striped, rocks are brown and bevelled, units draw above buildings. `AlertMonitor` also warns when 100+ scrap sits unspent with an idle Foundry.
- Terrain (`world/terrain/`, `data/terrain/*.tres`): a `TerrainType` resource defines a kind of ground — speed multiplier, spread penalty for shots fired from it (negative = steadier), shot range and AI sight multipliers, and passability (`OPEN`, `BLOCKS_MOVEMENT` = water: shots and sight pass over, `BLOCKS_ALL` = mountains). `TerrainZone` paints one type as a polygon; blocking zones build their own collider (`Layers.WORLD` or `Layers.WATER`) and must sit under `Nav` so paths avoid them. `Terrain.at(tree, point)` returns the ground at a point; each `Unit` applies it every frame to its `HoverMotor` and weapons. The HUD shows the terrain under your tank; the minimap draws the zones.

| Terrain | Speed | Spread of shots fired from it | Other |
|---|---|---|---|
| Rubble | 75% | +4° | |
| Swamp | 50% | +7° | AI sight −15% |
| High ground | 85% | −3° | shot range +20%, AI sight +25% |
| Lake | impassable | | shots and sight pass over |
| Mountains | impassable | | blocks shots and sight |
- Fog of war (`systems/visibility.gd`, `systems/fog_grid.gd`; rule `gameplay/rules/fog_of_war`, default **on**, toggle in the pause menu): `Visibility` keeps one `FogGrid` per team (50 px cells: unseen / explored / visible), refreshed about 4 times a second per team from every unit's `UnitStats.vision_radius` (times the ground's sight multiplier, so high ground sees further) and every Foundry's `vision_radius`. Sight is ray-cast and stops at rocks and mountains. Gameplay side: the Red commander only reacts to Blue units its team can see, and you can't select or target enemies hidden in the fog. Unit AI keeps its own cone perception (`ai/vision.gd`). Presentation side: `TopDownView` hides hidden enemy units, shots, explosions and scrap, draws the fog (`FogVisual`, from a `FogTexture` that the minimap shares) and keeps an enemy Foundry shown once found.
- `tests/`: `McpTestSuite` suites (files need `@tool`), run with godot-ai `test_run`.

## Conventions
- Every exported property, constant, signal and important variable has a `##` doc comment on the line above it; these show up as tooltips in the Godot Inspector.

## Tuning the feel (`data/units/light_tank.tres`)
- `acceleration`: lower = more slide when changing direction.
- `glide_drag`: lower = longer glide after releasing keys.
- `boost_multiplier`, `max_speed`, `turret_turn_speed`.
- The camera look-ahead is set on the `Camera` node in the arena (`look_ahead`, `max_look_ahead`, `follow_speed`).

## Roadmap (MVP)
1. ✅ Feel prototype: hover movement, turret aim, camera, test arena
2. ✅ Combat: weapons, projectiles, health, ammo, respawn, hit feedback
3. ✅ Enemy tank AI (FSM + navigation)
4. ✅ Economy: scrap, Harvester, Foundry deposit
5. ✅ Production: Foundry build queue, build menu
6. ✅ Commanding: selection + orders (Command pattern), control groups
7. ✅ Commander AI + win/lose on `map_01`
8. Gameplay polish pass, then assets (HUD/UI plan: issue #15)
