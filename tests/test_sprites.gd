@tool
extends McpTestSuite
## The generated pixel art (SpriteCatalog, assets/gfx): every unit type has its
## sheets, icon and model, and the effects and tiles exist.

## Mobile buildings use packed / deployed sheets instead of hull / top.
const MOBILE := ["foundry", "factory"]


func suite_name() -> String:
	return "sprites"


func test_every_unit_type_has_its_sheets() -> void:
	for file in DirAccess.get_files_at("res://data/units"):
		if not file.ends_with(".tres"):
			continue
		var key := file.get_basename()
		var art := SpriteCatalog.art_name(key)
		var names := [art, art + "_packed"] if MOBILE.has(key) else [art]
		for name in names:
			for team in [Team.Id.BLUE, Team.Id.RED]:
				for damage in 3:
					assert_false(SpriteCatalog.sheet(name, "hull", team, damage).is_empty(), "%s team %d damage %d" % [name, team, damage])
		assert_true(SpriteCatalog.unit_icon(key) != null, key + " icon")


func test_heading_frames_turn_clockwise_from_plus_x() -> void:
	assert_eq(SpriteCatalog.frame_of(0.0, 32), 0)
	assert_eq(SpriteCatalog.frame_of(PI * 0.5, 32), 8)
	assert_eq(SpriteCatalog.frame_of(-PI * 0.5, 32), 24)
	assert_eq(SpriteCatalog.frame_of(TAU - 0.01, 32), 0)
	assert_eq(SpriteCatalog.region(9, 48.0, 8), Rect2(48, 48, 48, 48))


func test_only_the_brood_glow_breathes() -> void:
	for key in ["skitter", "stalker", "brute", "gorger", "hive_core", "spawning_pit"]:
		var sheet := SpriteCatalog.sheet(key, "hull")
		var b: Array = sheet.get("breath", [])
		assert_eq(b.size(), 3, key)
		assert_true(sheet.glow != null, key + " glow")
		assert_true(is_equal_approx(UnitVisual.breath(sheet, 0.0), b[1]), key + " dimmest")
		assert_true(is_equal_approx(UnitVisual.breath(sheet, b[0] * 0.5), b[2]), key + " brightest")
	assert_eq(UnitVisual.breath(SpriteCatalog.sheet("scout", "hull"), 1.0), 1.0)


func test_damage_levels() -> void:
	assert_eq(SpriteCatalog.damage_level(1.0), 0)
	assert_eq(SpriteCatalog.damage_level(0.5), 1)
	assert_eq(SpriteCatalog.damage_level(0.2), 2)


func test_shots_and_effects_exist() -> void:
	for shot in ["shell", "bullet", "rocket_shot", "mortar_bomb"]:
		assert_false(SpriteCatalog.sheet(shot, "hull").is_empty(), shot)
	for effect in ["hit", "explosion_small", "explosion_large", "muzzle_gun", "muzzle_cannon", "smoke", "fire", "dust"]:
		assert_false(SpriteCatalog.effect(effect).is_empty(), effect)
		assert_true(SpriteCatalog.texture("effects/%s.png" % effect) != null, effect)
	for i in SpriteCatalog.SCRAP_PIECES:
		assert_true(SpriteCatalog.texture("sprites/scrap_%d.png" % i) != null, "scrap %d" % i)


func test_tiles_exist() -> void:
	for name in ["ground", "rock", "boundary", "scorch"]:
		assert_true(SpriteCatalog.texture("tiles/%s.png" % name) != null, name)
	for file in DirAccess.get_files_at("res://data/terrain"):
		if file.ends_with(".tres"):
			var type := load("res://data/terrain/" + file) as TerrainType
			assert_true(SpriteCatalog.terrain_texture(type) != null, file)


func test_blast_radius_picks_the_effect() -> void:
	assert_eq(ExplosionVisual.key_for(8.0), "hit")
	assert_eq(ExplosionVisual.key_for(26.0), "explosion_small")
	assert_eq(ExplosionVisual.key_for(75.0), "explosion_large")
