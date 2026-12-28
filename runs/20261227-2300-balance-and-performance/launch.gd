extends SceneTree
func _initialize(): _go.call_deferred()
func _go(): root.add_child(load(OS.get_cmdline_user_args()[0]).new())
