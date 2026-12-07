@tool
extends McpTestSuite
## Top-down sprites: every unit type has its art (SpriteCatalog), and the
## props and tiles exist.

## Mobile buildings use packed / deployed sprites instead of hull / top.
const MOBILE := ["foundry", "factory"]


func suite_name() -> String:
	return "sprites"


func test_every_unit_type_has_its_sprites() -> void:
	for file in DirAccess.get_files_at("res://data/units"):
		if not file.ends_with(".tres"):
			continue
		var key := file.get_basename()
		var stats := load("res://data/units/" + file) as UnitStats
		if MOBILE.has(key):
			assert_true(SpriteCatalog.texture("buildings/%s_packed.svg" % key) != null, key + " packed")
			assert_true(SpriteCatalog.texture("buildings/%s_deployed.svg" % key) != null, key + " deployed")
			continue
		if stats.hull_shape != UnitStats.HullShape.PERSON:
			assert_true(SpriteCatalog.texture("units/%s_hull.svg" % key) != null, key + " hull")
		if stats.top_part != UnitStats.TopPart.NONE:
			assert_true(SpriteCatalog.texture("units/%s_top.svg" % key) != null, key + " top")


func test_props_and_tiles_exist() -> void:
	for path in SpriteCatalog.SCRAP + [SpriteCatalog.MINE, SpriteCatalog.ROCK_TILE, SpriteCatalog.GROUND_TILE]:
		assert_true(SpriteCatalog.texture(path) != null, path)


func test_unit_rect_is_centred_and_spans_six_radii() -> void:
	var rect := SpriteCatalog.unit_rect(20.0)
	assert_eq(rect.size, Vector2(120, 120))
	assert_eq(rect.get_center(), Vector2.ZERO)


func test_every_terrain_type_has_a_tile() -> void:
	for file in DirAccess.get_files_at("res://data/terrain"):
		if file.ends_with(".tres"):
			var type := load("res://data/terrain/" + file) as TerrainType
			assert_true(SpriteCatalog.terrain_texture(type) != null, file)


func test_effect_sprites_exist() -> void:
	for path in [SpriteCatalog.EXPLOSION, SpriteCatalog.SCORCH]:
		assert_true(SpriteCatalog.texture(path) != null, path)
