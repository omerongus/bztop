extends McpTestSuite
## Team paint: the presets keep the art's own blue and red; any other colour
## gets a five-shade ramp from dark to light; sprites are one template.


func suite_name() -> String:
	return "team_palette"


func test_presets_are_exactly_the_original_blue_and_red() -> void:
	var blue := TeamPalette.paint(TeamPalette.preset_color("blue"))
	assert_eq(blue.ramp[0].to_html(false), "101c44")
	assert_eq(blue.ramp[4].to_html(false), "b4e2ff")
	assert_eq(blue.deep.to_html(false), "3f9cff")
	var red := TeamPalette.paint(TeamPalette.preset_color("red"))
	assert_eq(red.ramp[2].to_html(false), "b23022")
	assert_eq(red.bright.to_html(false), "ff9a7c")


func test_a_custom_colour_gets_a_ramp_from_dark_to_light() -> void:
	for color in [Color("#4fb04a"), Color("#e0a020"), Color("#9040c0"), Color("#d0d0d0")]:
		var paint := TeamPalette.paint(color)
		assert_eq(paint.ramp.size(), 5)
		for i in 4:
			assert_true(paint.ramp[i].v < paint.ramp[i + 1].v + 0.0001, "%s: shade %d is darker than %d" % [color.to_html(false), i, i + 1])
		assert_true(absf(paint.ramp[2].h - color.h) < 0.01 or color.s < 0.1, "the middle shade keeps the hue")
		assert_eq(paint.worn.size(), 5)
		assert_true(paint.worn[2].v < paint.ramp[2].v, "worn paint is darker")


func test_team_materials_are_cached_per_colour() -> void:
	var a := SpriteCatalog.team_material(Team.Id.BLUE)
	assert_true(a == SpriteCatalog.team_material(Team.Id.BLUE))
	assert_true(a != SpriteCatalog.team_material(Team.Id.RED))
	assert_true(a != SpriteCatalog.team_material(Team.Id.BLUE, true), "glow layers add light instead of mixing")


func test_team_sprites_are_templates_the_game_recolours() -> void:
	var sheet := SpriteCatalog.sheet("heavy", "hull", Team.Id.RED)
	assert_true(sheet.get("painted", false))
	assert_true(SpriteCatalog.sheet("heavy", "hull", Team.Id.BLUE).texture == sheet.texture, "one sheet for every team")
	assert_false(SpriteCatalog.sheet("shell", "hull").get("painted", false), "shots have no team paint")
