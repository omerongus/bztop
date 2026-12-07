class_name SoundLibrary
extends Resource
## The game's sound effects by name (&"cannon", &"explosion_big", ...).

## StringName -> SoundRecipe.
@export var sounds := {}


func recipe(sound: StringName) -> SoundRecipe:
	return sounds.get(sound)
