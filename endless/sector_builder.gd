class_name SectorBuilder
extends Node
## First child of the endless sector scene (endless/sector.tscn). When the
## scene enters the tree, before the rest of it does, it generates the
## current sector (SectorLayout, from RunState's seed) and fills the scene
## with it: ground size and noise, relief, terrain, map walls, scrap fields,
## markers, Brood pits, and where the Foundry and the first units start.
## Ground and NavRegion build the height field and navmesh only after every
## node has entered, so they see all of it. Built inside the scene, so
## reloading the scene builds the same sector again.

## Seed used when the scene is run on its own (no run in progress).
const DEV_SEED := 12345
## Spawning Pit scene.
const PIT_SCENE := "res://units/brood/spawning_pit.tscn"
## Thickness (px) of the map's boundary walls.
const WALL_THICKNESS := 64.0
## How far (px) from the entry, toward the centre, the player's tank starts.
const PLAYER_OFFSET := 200.0
## px sideways from the player's spawn to the online co-op guest's spawn (on
## the side away from the Harvester).
const GUEST_OFFSET := 120.0
## How far (px) to the side of the entry the first Harvester starts.
const HARVESTER_OFFSET := 170.0
## Foundry exit and rally offsets (px), pointed toward the map centre.
const FOUNDRY_EXIT := 110.0
const FOUNDRY_RALLY := 240.0
## Carried units arrive this far (px) inward from the entry, spread this far
## apart (px) across it, alternating sides.
const ARRIVAL_DISTANCE := 260.0
const ARRIVAL_SPREAD := 70.0
## AI profile of the carried units that arrive driven by the AI.
const ARRIVAL_PROFILE := "res://data/ai/default_ai.tres"

## The sector built (null until the scene enters the tree).
var layout: SectorLayout
## Carried units still to place on arrival (see _arrive()).
var _arriving: Array[Dictionary] = []
## Health ratio the carried Foundry arrives with, or -1 when none came.
var _foundry_health := -1.0
## The entry, and the direction from it toward the map centre.
var _entry := Vector2.ZERO
var _inward := Vector2.ZERO


func _enter_tree() -> void:
	if layout != null:
		return
	var run := RunState.current
	layout = SectorLayout.generate(run.sector_seed() if run else DEV_SEED, run.depth if run else 0)
	SectorBuilder.build(get_parent(), layout)
	if run and run.depth > 0 and not run.carried.is_empty():
		_prepare_arrival(get_parent(), run)


func _ready() -> void:
	var run := RunState.current
	# The host spawns everything online; the guest gets copies instead.
	if run and run.depth > 0 and not NetSession.is_guest(get_tree()):
		_arrive.call_deferred()


## Before the sector's units enter the tree: the free starting Harvester gives
## way to the carried units, and the carried Foundry (the one the scene places)
## takes the health it came with, once it has its health component.
func _prepare_arrival(root: Node, run: RunState) -> void:
	(root.get_node("Spawns/BlueHarvester") as Respawner).enabled = false
	var foundry_scene := (root.get_node("Nav/Bases/BlueFoundry") as Foundry).scene_file_path
	for entry: Dictionary in run.carried:
		if _foundry_health < 0.0 and entry.scene == foundry_scene:
			_foundry_health = entry.health
		else:
			_arriving.append(entry)
	_entry = layout.entry
	_inward = (-layout.entry).normalized()


## Places the carried units, sets the carried Foundry's health and the carried
## bank, then clears the run's carry (deferred from _ready()).
func _arrive() -> void:
	var tree := get_tree()
	var foundry := get_parent().get_node("Nav/Bases/BlueFoundry") as Foundry
	if _foundry_health >= 0.0:
		foundry.health.current = foundry.health.max_health * _foundry_health
	for k in _arriving.size():
		var entry := _arriving[k]
		var side := (k + 1) / 2 * ARRIVAL_SPREAD * (1.0 if k % 2 == 0 else -1.0)
		var spot := Terrain.open_spot(tree, _entry + _inward * ARRIVAL_DISTANCE
			+ _inward.orthogonal() * side)
		var scene := load(entry.scene) as PackedScene
		var unit := UnitFactory.spawn(scene, Team.Id.BLUE, spot, SpawnLayers.units(tree),
			UnitFactory.ControllerKind.AI, load(ARRIVAL_PROFILE) as AIProfile)
		unit.health.current = unit.health.max_health * entry.health
	var run := RunState.current
	if run and run.carried_scrap >= 0:
		var economy := Economy.of(tree)
		if economy:
			economy.set_scrap(Team.Id.BLUE, run.carried_scrap)
	_arriving.clear()
	if run:
		run.carried.clear()
		run.carried_scrap = -1


## Fills the sector scene `root` (see endless/sector.tscn) with `layout`.
## Every node made is owned by `root`, like nodes saved in a map scene
## (Ground only reads the HeightFeatures of its own scene).
static func build(root: Node, layout: SectorLayout) -> void:
	var area := layout.area
	var ground := root.get_node("Ground") as Ground
	ground.area = area
	ground.noise_seed = layout.sector_seed
	(root.get_node("Nav") as NavRegion).bounds = area
	(root.get_node("MatchSystems") as MatchSystems).map_bounds = area
	_add_walls(root, area)
	var heights := root.get_node("Heights")
	var i := 0
	for feature in layout.height_features():
		feature.name = "Relief%d" % i
		_adopt(root, heights, feature)
		i += 1
	i = 0
	for spec: Dictionary in layout.zones:
		var zone := TerrainZone.new()
		zone.name = "Zone%d" % i
		zone.position = spec.position
		zone.type = load("res://data/terrain/%s.tres" % spec.type) as TerrainType
		zone.polygon = spec.polygon
		# Lakes block movement: under Nav, so the navmesh routes round them.
		_adopt(root, root.get_node("Nav/Terrain" if spec.type == "lake" else "Terrain"), zone)
		i += 1
	i = 0
	for spec: Dictionary in layout.fields:
		var field := ScrapField.new()
		field.name = "Field%d" % i
		field.position = spec.position
		field.max_pieces = SectorModifier.scrap_pieces(spec.pieces, SectorModifier.current())
		field.radius = spec.radius
		_adopt(root, root.get_node("Scrap"), field)
		i += 1
	var markers := root.get_node("Markers")
	_add_marker(root, markers, "Entry", layout.entry)
	_add_marker(root, markers, "Exit", layout.exit)
	for k in layout.maws.size():
		_add_marker(root, markers, "Maw%d" % (k + 1), layout.maws[k])
	for k in layout.expands.size():
		_add_marker(root, markers, "Expand%d" % (k + 1), layout.expands[k])
	var lift := LiftPoint.new()
	lift.name = "LiftPoint"
	lift.position = layout.exit
	_adopt(root, markers, lift)  # not the root: it is busy adding its children
	var pit_scene := load(PIT_SCENE) as PackedScene
	for k in layout.pits.size():
		var pit := pit_scene.instantiate() as Unit
		pit.name = "Pit%d" % (k + 1)
		pit.team = Brood.TEAM
		pit.position = layout.pits[k]
		_adopt(root, root.get_node("Nav/Bases"), pit)
	var inward := (-layout.entry).normalized()
	var foundry := root.get_node("Nav/Bases/BlueFoundry") as Foundry
	foundry.position = layout.entry
	foundry.exit_offset = inward * FOUNDRY_EXIT
	foundry.rally_offset = inward * FOUNDRY_RALLY
	(root.get_node("Spawns/PlayerSpawn") as Node2D).position = layout.entry + inward * PLAYER_OFFSET
	(root.get_node("Spawns/GuestPlayerSpawn") as Node2D).position = layout.entry \
		+ inward * PLAYER_OFFSET - inward.orthogonal() * GUEST_OFFSET
	(root.get_node("Spawns/BlueHarvester") as Node2D).position = layout.entry + inward.orthogonal() * HARVESTER_OFFSET


## The four boundary walls round `area`, under Nav/Walls.
static func _add_walls(root: Node, area: Rect2) -> void:
	var walls := root.get_node("Nav/Walls")
	var centre := area.get_center()
	var half := area.size * 0.5
	var t := WALL_THICKNESS
	var specs := [
		["North", Vector2(centre.x, area.position.y - t * 0.5), Vector2(area.size.x + t * 2.0, t)],
		["South", Vector2(centre.x, area.end.y + t * 0.5), Vector2(area.size.x + t * 2.0, t)],
		["West", Vector2(area.position.x - t * 0.5, centre.y), Vector2(t, half.y * 2.0)],
		["East", Vector2(area.end.x + t * 0.5, centre.y), Vector2(t, half.y * 2.0)],
	]
	for spec: Array in specs:
		var wall := Block.new()
		wall.name = spec[0]
		wall.position = spec[1]
		wall.size = spec[2]
		wall.style = Block.Style.BOUNDARY
		_adopt(root, walls, wall)


static func _add_marker(root: Node, parent: Node, marker_name: String, at: Vector2) -> void:
	var marker := Marker2D.new()
	marker.name = marker_name
	marker.position = at
	_adopt(root, parent, marker)


## Adds `node` under `parent` and makes `root` its owner.
static func _adopt(root: Node, parent: Node, node: Node) -> void:
	parent.add_child(node)
	node.owner = root
