class_name AlertMonitor
extends Node
## Decides what is worth telling the player and raises EventBus.alert_raised:
## base or harvesters under attack, base critical, harvester lost, unit ready,
## scrap left unspent.
## Repeated alerts of one kind are throttled. Display is up to the UI
## (AlertFeed, Minimap pings).

## Minimum seconds between two alerts of the same kind.
const COOLDOWNS := {&"base": 10.0, &"harvester": 8.0, &"lost": 2.0, &"unspent": 45.0, &"packed": 40.0}
## "Foundry packed" is raised after it sits packed and still this many seconds.
const PACKED_SECONDS := 20.0
## "Unspent scrap" is raised when at least this much scrap sits in the bank...
const UNSPENT_SCRAP := 100
## ...with nothing in production for this many seconds.
const UNSPENT_SECONDS := 15.0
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
## Seconds the player has had UNSPENT_SCRAP or more with an idle Foundry.
var _idle_rich := 0.0
## Seconds the player's Foundry has been packed and standing still.
var _packed_idle := 0.0
## MobileBuildings already watched (instance id -> true).
var _watched := {}


func _ready() -> void:
	EventBus.unit_spawned.connect(_on_unit_spawned)
	EventBus.unit_destroyed.connect(_on_unit_destroyed)
	_watch_buildings.call_deferred()


func _physics_process(delta: float) -> void:
	_clock += delta
	_check_unspent(delta)
	_check_packed(delta)


## Reminds the player that a packed Foundry builds nothing.
func _check_packed(delta: float) -> void:
	var foundry := Foundry.of_team(get_tree(), team)
	if foundry == null or foundry.mode != MobileBuilding.Mode.PACKED or foundry.velocity.length() > 10.0:
		_packed_idle = 0.0
		return
	_packed_idle += delta
	if _packed_idle >= PACKED_SECONDS:
		_packed_idle = 0.0
		_raise(&"packed", "Foundry is packed: select it and press H to deploy", foundry.global_position, true)


## Reminds the player to spend a scrap pile while the Foundry sits idle.
func _check_unspent(delta: float) -> void:
	var economy := Economy.of(get_tree())
	var foundry := Foundry.of_team(get_tree(), team)
	if economy == null or foundry == null:
		return
	if economy.get_scrap(team) >= UNSPENT_SCRAP and foundry.production.items.is_empty() and foundry.is_deployed():
		_idle_rich += delta
	else:
		_idle_rich = 0.0
	if _idle_rich >= UNSPENT_SECONDS:
		_idle_rich = 0.0
		_raise(&"unspent", "%d scrap unspent: build at your Foundry (number keys)" % economy.get_scrap(team), foundry.global_position, false)


## Watches the team's Foundries and Factories (those on the map at start;
## built ones arrive through _on_unit_spawned).
func _watch_buildings() -> void:
	for building in MobileBuilding.of_team_all(get_tree(), team):
		_watch(building)


func _watch(building: MobileBuilding) -> void:
	if _watched.has(building.get_instance_id()):
		return
	_watched[building.get_instance_id()] = true
	building.health.damaged.connect(func(_amount, source): _on_building_damaged(building, source))
	building.unit_built.connect(func(unit: Unit):
		var hint := ", packed: select it and press H to deploy" if unit is MobileBuilding else ""
		_raise(&"built", "%s ready%s" % [unit.stats.display_name, hint], unit.global_position, false))
	building.mode_changed.connect(func(mode: MobileBuilding.Mode):
		if mode == MobileBuilding.Mode.DEPLOYED:
			var online := "building, repairs and scrap unloading online" if building is Foundry else "production online"
			_raise(&"deployed", "%s deployed: %s" % [building.display_name(), online], building.global_position, false))


func _on_building_damaged(foundry: MobileBuilding, source: Node) -> void:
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
		if unit is MobileBuilding:
			_watch.call_deferred(unit)  # once its components are ready

		else:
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
