extends Node
## Test build only: runs GDScript lines sent by the page (window.bz_cmd).
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	JavaScriptBridge.eval("window.bz_ready=1", true)
func _process(_d: float) -> void:
	var code = JavaScriptBridge.eval("var c=window.bz_cmd||'';window.bz_cmd='';c", true)
	if code == null or code == "": return
	var s := GDScript.new()
	s.source_code = "extends RefCounted\nfunc go(tree):\n\t" + str(code).replace(";", "\n\t") + "\n"
	var out := "compile error"
	if s.reload() == OK: out = str(s.new().go(get_tree()))
	JavaScriptBridge.eval("window.bz_out=" + JSON.stringify(out), true)
