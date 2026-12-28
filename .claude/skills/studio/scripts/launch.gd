extends SceneTree
## Starts a node script once the game's autoloads exist (it needs EventBus).
## The first user argument is the path of the script (see game.py).


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var node: Node = load(OS.get_cmdline_user_args()[0]).new()
	root.add_child(node)
