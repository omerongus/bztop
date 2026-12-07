class_name AudioDirector
extends Node2D
## Plays the game's sound effects (SoundLibrary recipes, synthesized by
## SoundSynth) in answer to game events, so no gameplay code plays sounds:
## weapons firing (WeaponData.fire_sound, via WeaponComponent.fired),
## explosions (WorldView.effect), alerts (EventBus.alert_raised), scrap
## coming in, getting in or out, the player being hit, and the hum of the
## player's vehicle (a soft hover drone that rises a little with speed).
##
## Positional sounds use a pool of AudioStreamPlayer2D voices on the "SFX"
## bus; sounds far off-screen are skipped, and each sound has a minimum
## interval. In first person an AudioListener2D sits on the player turned
## with the view, so sounds pan to where they are relative to where you look.
## Sound on/off is the project setting audio/sound_on (pause menu).

## Group of the director (see of()).
const GROUP := "audio_director"
## Project setting key: whether sound plays.
const SETTING := "audio/sound_on"
## Bus for sound effects.
const BUS := &"SFX"
## Simultaneous positional sounds.
const VOICES := 24
## Sounds farther than this (px) from the listener aren't played.
const HEARING := 1600.0
## Explosions with a radius (px) at least this big use the big sound.
const BIG_EXPLOSION := 40.0
## Engine pitch at rest and at this speed (px/s).
const ENGINE_FULL_SPEED := 320.0

@export var library: SoundLibrary = preload("res://audio/sound_library.tres")

var _voices: Array[AudioStreamPlayer2D] = []
var _next_voice := 0
## Sound name -> time (s) it last played.
var _last_played := {}
var _engine: AudioStreamPlayer
var _listener: AudioListener2D
var _body: Unit
var _scrap := -1
## Weapons already connected (instance id -> true).
var _weapons := {}


## The director, or null.
static func of(tree: SceneTree) -> AudioDirector:
	return tree.get_first_node_in_group(GROUP) as AudioDirector if tree else null


static func enabled() -> bool:
	return ProjectSettings.get_setting(SETTING, true)


static func set_enabled(value: bool) -> void:
	ProjectSettings.set_setting(SETTING, value)
	_apply_mute()


static func _apply_mute() -> void:
	AudioServer.set_bus_mute(0, not enabled())


func _ready() -> void:
	add_to_group(GROUP)
	_ensure_bus()
	_apply_mute()
	for i in VOICES:
		var voice := AudioStreamPlayer2D.new()
		voice.bus = BUS
		voice.max_distance = HEARING
		voice.attenuation = 1.4
		add_child(voice)
		_voices.append(voice)
	_engine = AudioStreamPlayer.new()
	_engine.bus = BUS
	var engine_recipe := library.recipe(&"engine")
	if engine_recipe:
		_engine.stream = SoundSynth.stream(engine_recipe)
	add_child(_engine)
	_listener = AudioListener2D.new()
	add_child(_listener)
	EventBus.unit_spawned.connect(_on_unit_spawned)
	EventBus.alert_raised.connect(func(_text, _pos, urgent: bool): play_ui(&"alert_urgent" if urgent else &"alert"))
	EventBus.player_unit_changed.connect(_on_player_changed)
	_connect_existing.call_deferred()
	_prepare.call_deferred()


## Renders every recipe once up front, so the first shot doesn't stall.
func _prepare() -> void:
	for sound in library.sounds:
		SoundSynth.stream(library.sounds[sound])


func _connect_existing() -> void:
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		_on_unit_spawned(node)
	_on_player_changed(get_tree().get_first_node_in_group(Unit.PLAYER_GROUP))
	var economy := Economy.of(get_tree())
	if economy:
		economy.scrap_changed.connect(_on_scrap_changed)


func _process(_delta: float) -> void:
	_update_engine()
	var view := FirstPersonView.of(get_tree())
	if FirstPersonView.is_on(get_tree()) and is_instance_valid(_body):
		_listener.global_position = _body.global_position
		_listener.rotation = view.yaw + PI * 0.5  # the view's forward is "up" for panning
		if not _listener.is_current():
			_listener.make_current()
	elif _listener.is_current():
		_listener.clear_current()  # back to the camera


## Plays `sound` at a ground point (skipped when too far, or too soon after the last one).
func play_at(sound: StringName, at: Vector2, volume_offset_db := 0.0) -> void:
	var recipe := _ready_to_play(sound)
	if recipe == null or at.distance_to(_listener_position()) > HEARING:
		return
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = SoundSynth.stream(recipe)
	voice.global_position = at
	voice.volume_db = recipe.volume_db + volume_offset_db
	voice.pitch_scale = 1.0 + randf_range(-recipe.pitch_jitter, recipe.pitch_jitter)
	voice.play()


## Plays `sound` without a position (alerts, the player's own events).
func play_ui(sound: StringName) -> void:
	var recipe := _ready_to_play(sound)
	if recipe == null:
		return
	var player := AudioStreamPlayer.new()
	player.bus = BUS
	player.stream = SoundSynth.stream(recipe)
	player.volume_db = recipe.volume_db
	player.pitch_scale = 1.0 + randf_range(-recipe.pitch_jitter, recipe.pitch_jitter)
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


## An explosion or impact (from WorldView.effect()).
func on_effect(_kind: StringName, at: Vector2, params: Dictionary) -> void:
	var radius: float = params.get("radius", 20.0)
	play_at(&"explosion_big" if radius >= BIG_EXPLOSION else &"explosion_small", at)


## The recipe if `sound` may play now (and marks it played), else null.
func _ready_to_play(sound: StringName) -> SoundRecipe:
	var recipe := library.recipe(sound)
	if recipe == null:
		return null
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(sound, -100.0)) < recipe.min_interval:
		return null
	_last_played[sound] = now
	return recipe


func _listener_position() -> Vector2:
	if _listener.is_current():
		return _listener.global_position
	var camera := get_viewport().get_camera_2d()
	return camera.get_screen_center_position() if camera else Vector2.ZERO


func _on_unit_spawned(node: Node) -> void:
	var unit := node as Unit
	if unit == null:
		return
	for weapon in [unit.get_node_or_null("Turret/PrimaryWeapon"), unit.get_node_or_null("Turret/SecondaryWeapon")]:
		if weapon is WeaponComponent and not _weapons.has(weapon.get_instance_id()):
			_weapons[weapon.get_instance_id()] = true
			(weapon as WeaponComponent).fired.connect(_on_fired)


func _on_fired(weapon: WeaponComponent, _direction: Vector2) -> void:
	if weapon.data and weapon.data.fire_sound != &"":
		play_at(weapon.data.fire_sound, weapon.global_position)


func _on_player_changed(node: Node) -> void:
	var body := node as Unit
	if body == null:
		return
	if is_instance_valid(_body) and _body != body:
		play_ui(&"hatch")
	_body = body
	if not body.health.damaged.is_connected(_on_player_hit):
		body.health.damaged.connect(_on_player_hit)


func _on_player_hit(_amount: float, _source: Node) -> void:
	play_ui(&"player_hit")


func _on_scrap_changed(team: Team.Id, total: int) -> void:
	if team != Hud.player_team(get_tree()):
		return
	if _scrap >= 0 and total > _scrap:
		play_ui(&"scrap")
	_scrap = total


## The hover drone of the player's vehicle: a bit louder and higher with speed; silent on foot.
func _update_engine() -> void:
	if _engine.stream == null:
		return
	var driving := is_instance_valid(_body) and not _body.stats.on_foot and _body.is_mobile() and not get_tree().paused
	if not driving:
		if _engine.playing:
			_engine.stop()
		return
	if not _engine.playing:
		_engine.play()
	var speed := clampf(_body.velocity.length() / ENGINE_FULL_SPEED, 0.0, 1.0)
	_engine.pitch_scale = 0.9 + speed * 0.3  # a hover drone: rises gently, never whines
	var recipe := library.recipe(&"engine")
	_engine.volume_db = recipe.volume_db - 6.0 + speed * 6.0


static func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) != -1:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, BUS)
	AudioServer.set_bus_send(index, &"Master")
