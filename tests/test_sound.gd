@tool
extends McpTestSuite
## Sound synthesis and the sound library.


func suite_name() -> String:
	return "sound"


func test_every_weapon_sound_exists_in_the_library() -> void:
	var library := load("res://audio/sound_library.tres") as SoundLibrary
	for file in DirAccess.get_files_at("res://weapons/data"):
		if not file.ends_with(".tres"):
			continue
		var weapon := load("res://weapons/data/" + file) as WeaponData
		assert_true(weapon.fire_sound == &"" or library.sounds.has(weapon.fire_sound), "%s: %s" % [file, weapon.fire_sound])


func test_sounds_stay_in_range_and_are_audible() -> void:
	var library := load("res://audio/sound_library.tres") as SoundLibrary
	for sound in library.sounds:
		var samples := SoundSynth.samples(library.sounds[sound], 1)
		var peak := 0.0
		for value in samples:
			peak = maxf(peak, absf(value))
		assert_true(peak <= 1.0, "%s within -1..1" % sound)
		assert_true(peak > 0.1, "%s audible" % sound)


func test_render_makes_16_bit_audio_of_the_right_length() -> void:
	var recipe := SoundRecipe.new()
	recipe.duration = 0.5
	var wav := SoundSynth.render(recipe, 1)
	assert_eq(wav.format, AudioStreamWAV.FORMAT_16_BITS)
	assert_eq(wav.data.size(), int(0.5 * SoundSynth.MIX_RATE) * 2)


func test_beeps_go_quiet_between_pulses() -> void:
	var recipe := SoundRecipe.new()
	recipe.duration = 0.4
	recipe.pulses = 2
	recipe.decay = 0.0
	var samples := SoundSynth.samples(recipe, 1)
	var gap := int(samples.size() * 0.4)  # 80% into the first pulse slot: off
	assert_true(absf(samples[gap]) < 0.01, "silent between beeps")
