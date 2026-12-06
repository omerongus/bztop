class_name AlertMonitor
extends Node
## Decides what is worth telling the player and raises EventBus.alert_raised:
## base or harvesters under attack, base critical, harvester lost, unit ready.
## Repeated alerts of one kind are throttled. Display is up to the UI
## (AlertFeed, Minimap pings).

## Minimum seconds between two alerts of the same kind.
const COOLDOWNS := {&"base": 10.0, &"harvester": 8.0, &"lost": 2.0}
## Below this Foundry health ratio, "Base critical!" is raised (once).
const CRITICAL_RATIO := 0.3

## Team whose events are reported (set by MatchSystems).
@export var team: Team.Id = Team.Id.BLUE

## Game-time clock (scaled, stops while paused).
var _clock := 0.0
## Kind -> _clock value of its last alert.
var _last := {}
## Foundries already reported as critical (instance id -> true).
var _critical := {}


func _ready() -> void:
	EventBus.unit_spawned.connect(_on_unit_spawned)
	EventBus.unit_destroyed.connect(_on_unit_destroyed)
	_watch_foundries.call_deferred()


func _physics_process(delta: float) -> void:
	_clock += delta


func _watch_foundries() -> void:
	for node in get_tree().get_nodes_in_group(Foundry.GROUP):
		var foundry := node as Foundry
		if foundry.team != team:
			continue
		foundry.health.damaged.connect(func(_amount, source): _on_foundry_damaged(foundry, source))
		foundry.production.item_finished.connect(func(item: BuildableData):
			_raise(&"built", "%s ready" % item.display_name, foundry.global_position + foundry.rally_offset, false))


func _on_foundry_damaged(foundry: Foundry, source: Node) -> void:
	if not _is_hostile(source):
		return
	if foundry.health.ratio() < CRITICAL_RATIO and not _critical.has(foundry.get_instance_id()):
		_critical[foundry.get_instance_id()] = true
		_raise(&"critical", "Base critical!", foundry.global_position, true)
	else:
		_raise(&"base", "Base under attack!", foundry.global_position, true)


func _on_unit_spawned(node: Node) -> void:
	var unit := node as Unit
	if unit and unit.team == team:
		unit.health.damaged.connect(func(_amount, source): _on_unit_damaged(unit, source))


func _on_unit_damaged(unit: Unit, source: Node) -> void:
	if is_instance_valid(unit) and unit.controller is HarvesterController and _is_hostile(source):
		_raise(&"harvester", "Harvester under attack", unit.global_position, true)


func _on_unit_destroyed(node: Node) -> void:
	var unit := node as Unit
	if unit and unit.team == team and unit.controller is HarvesterController:
		_raise(&"lost", "Harvester lost", unit.global_position, true)


func _is_hostile(source: Node) -> bool:
	if not is_instance_valid(source):
		return true  # unknown attacker: assume the worst
	var source_team = source.get("team")
	return source_team == null or source_team != team


func _raise(kind: StringName, text: String, position: Vector2, urgent: bool) -> void:
	if _last.has(kind) and _clock - _last[kind] < COOLDOWNS.get(kind, 0.0):
		return
	_last[kind] = _clock
	EventBus.alert_raised.emit(text, position, urgent)
