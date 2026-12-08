class_name ScreenEffects
extends CanvasLayer
## The screen effects over a match, above the world and below the HUD: Tired
## Tube on the top-down view (an old console), Field Glass in first person
## (scratched glass), and Bad Feed only while something is wrong (a lost unit
## or building, the player's machine badly hit), fading back out. They never
## bend the picture, so clicks land where they look. Off switch in Settings.

## Project setting: whether the effects are shown (saved by SettingsStore).
const SETTING := "gameplay/view/screen_effects"
## Bad Feed strength added by each kind of bad news, and its fade per second.
const LOSS := 0.7
const HEAVY_HIT := 1.0
const FADE := 0.9

var _tube: ColorRect
var _glass: ColorRect
var _feed: ColorRect
var _bad := 0.0
var _watched_body: Unit


static func enabled() -> bool:
	return ProjectSettings.get_setting(SETTING, true)


static func set_enabled(on: bool) -> void:
	ProjectSettings.set_setting(SETTING, on)


func _ready() -> void:
	layer = 6  # above the first-person view (5), below the HUD (10)
	_tube = _pass("tired_tube")
	_glass = _pass("field_glass")
	_feed = _pass("bad_feed")
	EventBus.unit_destroyed.connect(_on_lost)
	EventBus.building_destroyed.connect(_on_lost)


func _pass(shader: String) -> ColorRect:
	# Each pass reads the screen as the passes below left it.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	var rect := ColorRect.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://view/screen/%s.gdshader" % shader)
	rect.material = material
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.visible = false
	add_child(rect)
	return rect


func _process(delta: float) -> void:
	var on := enabled()
	var first_person := FirstPersonView.is_on(get_tree())
	_show(_tube, on and not first_person)
	_show(_glass, on and first_person)
	_watch_body()
	_bad = move_toward(_bad, 0.0, FADE * delta)
	_show(_feed, on and _bad > 0.01)
	(_feed.material as ShaderMaterial).set_shader_parameter("strength", minf(_bad, 1.0))


## A hidden pass needs no screen copy either.
func _show(rect: ColorRect, shown: bool) -> void:
	rect.visible = shown
	(get_child(rect.get_index() - 1) as BackBufferCopy).visible = shown


func _watch_body() -> void:
	var body := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	if body == _watched_body:
		return
	_watched_body = body
	if body and body.health and not body.health.damaged.is_connected(_on_body_damaged):
		body.health.damaged.connect(_on_body_damaged.bind(body))


func _on_body_damaged(_amount: float, _source: Node, body: Unit) -> void:
	if body == _watched_body and is_instance_valid(body) and body.health.ratio() <= SpriteCatalog.CRITICAL:
		_bad = HEAVY_HIT


func _on_lost(node: Node) -> void:
	if node.get("team") == Visibility.player_team(get_tree()):
		_bad = maxf(_bad, LOSS)
