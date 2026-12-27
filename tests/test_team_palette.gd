@tool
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


func test_the_other_side_always_stands_out() -> void:
	for entry in TeamPalette.CHOICES:
		var other := TeamPalette.opponent_for(entry.color)
		assert_true(TeamPalette.distance(entry.color, other) >= TeamPalette.MIN_DISTANCE, "%s vs its opponent" % entry.name)
	assert_eq(TeamPalette.opponent_for(TeamPalette.preset_color("blue")), TeamPalette.preset_color("red"), "blue keeps the red enemy")
	assert_eq(TeamPalette.opponent_for(TeamPalette.preset_color("red")), TeamPalette.preset_color("blue"), "red gets the blue enemy")
	assert_true(TeamPalette.distance(TeamPalette.hue_color(0.02), TeamPalette.preset_color("red")) < TeamPalette.MIN_DISTANCE, "a near-red pick is too close to red")


func test_match_colours_follow_the_pick() -> void:
	var saved = ProjectSettings.get_setting(Team.PLAYER_COLOR_SETTING, null)
	Team.set_player_color(Color("#4fb04a"))
	Team.apply_match_colors(Team.Id.RED)
	assert_eq(Team.paint_colors[Team.Id.RED], Color("#4fb04a"), "the player's team gets the pick")
	assert_true(TeamPalette.distance(Team.paint_colors[Team.Id.BLUE], Color("#4fb04a")) >= TeamPalette.MIN_DISTANCE)
	Team.apply_match_colors(Team.Id.BLUE, {Team.Id.BLUE: Color.RED, Team.Id.RED: Color.BLUE})
	assert_eq(Team.paint_colors[Team.Id.BLUE], Color.RED, "an online match uses the agreed colours")
	if saved == null:
		ProjectSettings.set_setting(Team.PLAYER_COLOR_SETTING, null)
	else:
		ProjectSettings.set_setting(Team.PLAYER_COLOR_SETTING, saved)
	Team.apply_match_colors(Team.Id.BLUE)


func test_the_colour_pick_is_saved() -> void:
	assert_true(SettingsStore.keys().has(Team.PLAYER_COLOR_SETTING))


func test_online_colours_are_agreed_by_the_host() -> void:
	var blue := TeamPalette.preset_color("blue")
	var red := TeamPalette.preset_color("red")
	var green := Color("#4fb04a")
	assert_eq(NetSession.match_colors_for(blue, red)[Team.Id.RED], red, "different colours stay")
	assert_eq(NetSession.match_colors_for(green, red)[Team.Id.BLUE], green, "the host keeps their pick")
	var clash := NetSession.match_colors_for(blue, Color("#3a70d0"))
	assert_true(TeamPalette.distance(clash[Team.Id.BLUE], clash[Team.Id.RED]) >= TeamPalette.MIN_DISTANCE, "a clash is fixed on the guest")
	assert_eq(clash[Team.Id.BLUE], blue)
	var unset := NetSession.match_colors_for(green, Color(0, 0, 0, 0))
	assert_true(TeamPalette.distance(unset[Team.Id.BLUE], unset[Team.Id.RED]) >= TeamPalette.MIN_DISTANCE, "no colour from the guest")


func test_first_person_models_take_the_team_paint() -> void:
	var saved: Color = Team.paint_colors.get(Team.Id.BLUE, TeamPalette.preset_color("blue"))
	Team.paint_colors[Team.Id.BLUE] = Color("#4fb04a")
	var green := _team_surface_color(PixelModels.mesh("heavy", "hull", Team.Id.BLUE))
	Team.paint_colors[Team.Id.BLUE] = TeamPalette.preset_color("blue")
	var blue := _team_surface_color(PixelModels.mesh("heavy", "hull", Team.Id.BLUE))
	Team.paint_colors[Team.Id.BLUE] = saved
	assert_eq(green, TeamPalette.paint(Color("#4fb04a")).ramp[2])
	assert_eq(blue, TeamPalette.preset_color("blue"))


func _team_surface_color(mesh: Mesh) -> Color:
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i) as StandardMaterial3D
		if material and material.resource_name == "team":
			return material.albedo_color
	return Color.BLACK
