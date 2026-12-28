extends SceneTree
## Starts arena.gd once the game's autoloads exist (it needs EventBus).


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var here: String = get_script().resource_path.get_base_dir()
	root.add_child(load(here.path_join("arena.gd")).new())
