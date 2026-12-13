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
## How far (px) to the side of the entry the first Harvester starts.
const HARVESTER_OFFSET := 170.0
## Foundry exit and rally offsets (px), pointed toward the map centre.
const FOUNDRY_EXIT := 110.0
const FOUNDRY_RALLY := 240.0

## The sector built (null until the scene enters the tree).
var layout: SectorLayout


func _enter_tree() -> void:
	if layout != null:
		return
	var run := RunState.current
	layout = SectorLayout.generate(run.sector_seed() if run else DEV_SEED, run.depth if run else 0)
	SectorBuilder.build(get_parent(), layout)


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
		field.max_pieces = spec.pieces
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
