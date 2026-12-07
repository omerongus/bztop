@tool
class_name SpriteCatalog
## The top-down sprites (original SVG art in assets/sprites): for each unit
## type a hull and a top part (turret, hopper, crane...), for each mobile
## building a packed and a deployed look, plus props and ground tiles. Units
## are looked up by the file name of their UnitStats (data/units/<name>.tres
## -> units/<name>_hull.svg). Magenta areas take the team colour
## (team_tint.gdshader). Where a sprite is missing, the visual draws its old
## shapes.

const ROOT := "res://assets/sprites/"
## Size of a unit sprite in unit radii (the art: 120 px across, radius 20 px, facing +X).
const SPAN := 6.0
## Inside width of the hopper sprite (harvester_top.svg) as a fraction of the sprite.
const HOPPER_INSIDE := 17.0 / 120.0
## The team tint shader.
const TEAM_SHADER := "res://view/top_down/sprites/team_tint.gdshader"
## Scrap piece variants.
const SCRAP: Array[String] = ["props/scrap_a.svg", "props/scrap_b.svg", "props/scrap_c.svg"]
const MINE := "props/mine.svg"
## Explosion burst and the scorch mark it leaves.
const EXPLOSION := "props/explosion.svg"
const SCORCH := "props/scorch.svg"
## Tiles repeated over rocks and the ground.
const ROCK_TILE := "tiles/rock.svg"
const GROUND_TILE := "tiles/ground.svg"

## Loaded textures by path (null = no such sprite).
static var _cache := {}


## The texture at ROOT + `path`, or null if there is none (cached).
static func texture(path: String) -> Texture2D:
	if not _cache.has(path):
		var full := ROOT + path
		_cache[path] = load(full) as Texture2D if ResourceLoader.exists(full) else null
	return _cache[path]


## Sprite name of a unit or building: its UnitStats file name ("light_tank").
static func key_of(unit: Unit) -> String:
	return unit.stats.resource_path.get_file().get_basename() if unit and unit.stats else ""


## {hull, top}: the textures of `unit` (null where it has none).
static func unit_sprites(unit: Unit) -> Dictionary:
	var key := key_of(unit)
	return {hull = texture("units/%s_hull.svg" % key), top = texture("units/%s_top.svg" % key)}


## {packed, deployed}: the textures of a Foundry or Factory.
static func building_sprites(building: MobileBuilding) -> Dictionary:
	var key := key_of(building)
	return {packed = texture("buildings/%s_packed.svg" % key), deployed = texture("buildings/%s_deployed.svg" % key)}


## A team tint material for one visual (each visual its own: the team colour is a parameter).
static func team_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(TEAM_SHADER)
	return material


## Where a unit sprite is drawn around the unit, for radius `r`.
static func unit_rect(r: float) -> Rect2:
	var side := r * SPAN
	return Rect2(-side * 0.5, -side * 0.5, side, side)


## Fill tile of a terrain type: tiles/terrain_<TerrainType file name>.svg, or null.
static func terrain_texture(type: TerrainType) -> Texture2D:
	return texture("tiles/terrain_%s.svg" % type.resource_path.get_file().get_basename()) if type else null
