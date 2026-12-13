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


## A loop's last sample leads smoothly into its first (no click at the seam).
func test_loops_have_no_seam_click() -> void:
	var library := load("res://audio/sound_library.tres") as SoundLibrary
	var samples := SoundSynth.samples(library.sounds[&"engine"], 1)
	var seam := absf(samples[samples.size() - 1] - samples[0])
	var typical := 0.0
	for i in range(1, 2000):
		typical = maxf(typical, absf(samples[i] - samples[i - 1]))
	assert_true(seam <= typical * 1.5, "seam jump %f vs typical step %f" % [seam, typical])


## The SFX bus must come from the project's default bus layout. Web builds
## lose all output of the Master bus once a bus is added at runtime (see
## kb/gotchas/web-build-no-sound.md), so AudioDirector must find it already there.
func test_sfx_bus_is_declared_in_the_default_layout() -> void:
	var layout := load("res://default_bus_layout.tres") as AudioBusLayout
	assert_true(layout != null, "default bus layout loads")
	assert_eq(layout.get("bus/1/name"), &"SFX")
	assert_eq(layout.get("bus/1/send"), &"Master")
	assert_true(AudioServer.get_bus_index(AudioDirector.BUS) != -1, "SFX bus exists at run time")
