class_name AlertMonitor
extends Node
## Decides what is worth telling the player and raises EventBus.alert_raised:
## base or harvesters under attack, base critical, harvester lost, unit ready,
## scrap left unspent; you under fire (by what, from where), your vehicle or
## pilot destroyed (by what; when the new tank comes), your units lost.
## Repeated alerts of one kind are throttled. Display is up to the UI
## (AlertFeed, Minimap pings).

## Minimum seconds between two alerts of the same kind.
const COOLDOWNS := {&"base": 10.0, &"harvester": 8.0, &"lost": 2.0, &"unspent": 45.0, &"packed": 40.0,
	&"under_fire": 6.0, &"unit_lost": 2.0}
## Compass names for directions, starting east and turning clockwise (y down).
const COMPASS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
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
## Bodies the player has driven (instance id -> true): their loss is "yours".
var _player_bodies := {}
## Last hostile attacker of each of the team's units (instance id -> "Red Heavy Tank").
var _attackers := {}


func _ready() -> void:
	EventBus.unit_spawned.connect(_on_unit_spawned)
	EventBus.unit_destroyed.connect(_on_unit_destroyed)
	EventBus.player_unit_changed.connect(func(body: Node): _player_bodies[body.get_instance_id()] = true)
	_watch_buildings.call_deferred()


func _physics_process(delta: float) -> void:
	_clock += delta
	if TutorialDirector.of(get_tree()) != null:
		return  # the tutorial says what to do next; no reminders on top of it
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
		_raise(&"packed", "Foundry is packed: select it and press {order_hold} to deploy", foundry.global_position, true)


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
		var hint := ", packed: select it and press {order_hold} to deploy" if unit is MobileBuilding else ""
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
	if not is_instance_valid(unit) or not _is_hostile(source):
		return
	if is_instance_valid(source):
		_attackers[unit.get_instance_id()] = describe(source)
	if unit.controller is HarvesterController:
		_raise(&"harvester", "Harvester under attack", unit.global_position, true)
	elif is_you(unit) and is_instance_valid(source) and source is Node2D:
		_raise(&"under_fire", "Under fire: %s to the %s" % [describe(source), compass((source as Node2D).global_position - unit.global_position)],
			unit.global_position, true)


func _on_unit_destroyed(node: Node) -> void:
	var unit := node as Unit
	if unit == null or unit.team != team:
		return
	var by: String = _attackers.get(unit.get_instance_id(), "")
	_attackers.erase(unit.get_instance_id())
	var by_text := " by %s" % by if by != "" else ""
	if unit.controller is HarvesterController:
		_raise(&"lost", "Harvester lost%s" % by_text, unit.global_position, true)
	elif unit.stats.on_foot and is_you(unit):
		var respawner := _player_respawner()
		var next := ": a new tank comes out %s in %d s" % [respawner.place_name(), ceili(respawner.respawn_delay)] if respawner else ""
		_raise(&"you", "Pilot killed%s%s" % [by_text, next], unit.global_position, true)
	elif _player_bodies.has(unit.get_instance_id()):
		_report_vehicle_loss.call_deferred(unit.stats.display_name, by_text, unit.global_position)
	elif unit.controller is UnitAIController and not unit is MobileBuilding:
		_raise(&"unit_lost", "%s lost%s" % [unit.stats.display_name, by_text], unit.global_position, false)


## The player's vehicle died: say what killed it and, if the pilot got out,
## what to do next (deferred: the ejection happens in the same frame).
func _report_vehicle_loss(vehicle_name: String, by_text: String, at: Vector2) -> void:
	var body := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	var next := ""
	if body and body.stats.on_foot:
		next = ": you ejected! Get into an empty vehicle ({hop_out})"
		if _player_respawner():
			next += ", or call a new tank in %d s" % ceili(Respawner.RECALL_SECONDS)
	_raise(&"you", "Your %s was destroyed%s%s" % [vehicle_name, by_text, next], at, true)


## The Respawner that gives the player new tanks, or null when they get none.
func _player_respawner() -> Respawner:
	var respawner := get_tree().get_first_node_in_group(Respawner.PLAYER_GROUP) as Respawner
	return respawner if respawner and respawner.respawn else null


## Whether this machine's player drives `unit` (in co-op the partner's body is
## a player's too, but not yours).
static func is_you(unit: Unit) -> bool:
	return unit.controller is PlayerController and (unit.controller as PlayerController).is_local()


## "Red Heavy Tank" (team and name of a unit or building; "enemy fire" otherwise).
static func describe(source: Node) -> String:
	var unit := source as Unit
	if unit == null:
		return "enemy fire"
	var shown_team := unit.look_team()
	return "%s %s" % [Team.Id.keys()[shown_team].capitalize(), unit.stats.display_name]


## Compass name of a direction on the ground ("north-east").
static func compass(direction: Vector2) -> String:
	var sector := wrapi(roundi(direction.angle() / (TAU / 8.0)), 0, 8)
	return COMPASS[sector]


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
