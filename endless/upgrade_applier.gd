class_name UpgradeApplier
extends Node
## Gives the run's picked upgrades (RunState.upgrades) to the player's team
## (ENDLESS): every Blue unit and Respawner present, and every one spawned
## later. Each node counts how many upgrades it has (APPLIED_META), so an
## upgrade is applied once. Added by SiegeDirector._ready.


## Meta key on a unit or Respawner: how many of the run's upgrades it has.
const APPLIED_META := &"run_upgrades_applied"


## Listens for new units and for new picks, and applies the picks there are.
func _ready() -> void:
	EventBus.unit_spawned.connect(_on_spawned)
	var run := RunState.current
	if run:
		run.upgrades_changed.connect(apply_all)
	apply_all.call_deferred()  # units placed by the scene are ready by then


## Applies the picks to every node of the player's team that lacks them.
func apply_all() -> void:
	var team := Visibility.player_team(get_tree())
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit and unit.team == team:
			apply_to(unit)
	for node in get_tree().root.find_children("*", "", true, false):
		var respawner := node as Respawner
		if respawner and respawner.team == team:
			apply_to_respawner(respawner)


## A new unit of the player's team gets the picks (its health is set up
## already: Unit._ready runs HealthComponent.setup before unit_spawned).
func _on_spawned(node: Node) -> void:
	var unit := node as Unit
	if unit and unit.team == Visibility.player_team(get_tree()):
		apply_to(unit)


## Applies the run's upgrades `unit` does not have yet. No run, no effect.
static func apply_to(unit: Unit) -> void:
	var run := RunState.current
	if run == null:
		return
	var done: int = unit.get_meta(APPLIED_META, 0)
	for i in range(done, run.upgrades.size()):
		var effects := (load(run.upgrades[i]) as RunUpgrade).effects
		for stat in effects:
			_apply_unit_stat(unit, stat, effects[stat])
	unit.set_meta(APPLIED_META, run.upgrades.size())


## Applies one stat factor to `unit`. Respawn delays belong to the Respawner
## (apply_to_respawner); REAR_HITS, PIERCE and MINES are read when they are
## needed (RunState.team_factor).
static func _apply_unit_stat(unit: Unit, stat: RunUpgrade.Stat,
		factor: float) -> void:
	match stat:
		RunUpgrade.Stat.HULL:
			var health := unit.health
			health.max_health *= factor
			health.current = minf(health.current * factor, health.max_health)
		RunUpgrade.Stat.RELOAD:
			_scale_reload(unit, factor)
		RunUpgrade.Stat.DEFENCE_RELOAD:
			if unit.stats.role == UnitStats.Role.DEFENSE:
				_scale_reload(unit, factor)
		RunUpgrade.Stat.SPEED:
			unit.speed_bonus *= factor
		RunUpgrade.Stat.VISION:
			unit.vision_multiplier *= factor
		RunUpgrade.Stat.BUILD:
			if unit is MobileBuilding:
				(unit as MobileBuilding).production.speed *= factor


static func _scale_reload(unit: Unit, factor: float) -> void:
	var weapons: Array[WeaponComponent] = [unit.primary, unit.secondary]
	for weapon in weapons:
		if weapon:
			weapon.interval_multiplier *= factor


## Applies the run's upgrades `respawner` does not have yet: its respawn delay.
static func apply_to_respawner(respawner: Respawner) -> void:
	var run := RunState.current
	if run == null:
		return
	var done: int = respawner.get_meta(APPLIED_META, 0)
	for i in range(done, run.upgrades.size()):
		var effects := (load(run.upgrades[i]) as RunUpgrade).effects
		respawner.respawn_delay *= effects.get(RunUpgrade.Stat.RESPAWN, 1.0)
	respawner.set_meta(APPLIED_META, run.upgrades.size())
