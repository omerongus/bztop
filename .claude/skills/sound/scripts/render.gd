extends Node
## Renders sounds of the game's library to WAV files. Started by sounds.py,
## never by hand. The user arguments are this file and a JSON:
##   {"set": {"cannon.decay": 3.0}, "names": ["cannon"], "out": "/a/folder"}
## No names: all of them. Prints one line "SOUND {json}" for each.

const LIBRARY := "res://audio/sound_library.tres"


func _ready() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[1]))
	var library := load(LIBRARY) as SoundLibrary
	for change: String in plan.set:
		var parts := change.split(".")
		var recipe := library.recipe(StringName(parts[0])) if parts.size() == 2 else null
		if recipe == null or not parts[1] in _numbers(recipe):
			print("BAD There is no number \"%s\" to change" % change)
			get_tree().quit(1)
			return
		var old: Variant = recipe.get(parts[1])
		recipe.set(parts[1], roundi(plan.set[change]) if old is int else bool(plan.set[change]) if old is bool else plan.set[change])
	for sound: StringName in library.sounds:
		if plan.names.is_empty() or String(sound) in plan.names:
			var recipe := library.recipe(sound)
			SoundSynth.render(recipe, 1).save_to_wav("%s/%s.wav" % [plan.out, sound])
			print("SOUND ", JSON.stringify({"name": sound, "numbers": _numbers(recipe)}))
	get_tree().quit()


func _numbers(recipe: SoundRecipe) -> Dictionary:
	var result := {}
	for property in recipe.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.type in [TYPE_FLOAT, TYPE_INT, TYPE_BOOL]:
			result[property.name] = recipe.get(property.name)
	return result
