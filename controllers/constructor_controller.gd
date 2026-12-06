class_name ConstructorController
extends UnitAIController
## Constructor AI: carries out BuildOrders. It drives next to the site, waits
## for it to be clear, works for the structure's build_time (the crane points
## at the site) and leaves the finished structure there. Unarmed: it doesn't
## look for fights.
## Orders: Build = see above (paid when given; refunded if another order
## replaces it before it is finished). Move / Hold / Follow / Return as usual
## (they drop the job). Attack: ignored.

## Emitted when a structure is finished.
signal structure_built(structure: Unit)

const CONSTRUCTOR_STATES := {
	&"standby": preload("res://ai/states/standby_state.gd"),
	&"construct": preload("res://ai/states/constructor/construct_state.gd"),
	&"move": preload("res://ai/states/move_state.gd"),
}

## Structure being built (null = no job).
var job: BuildableData
## Where it goes.
var site := Vector2.ZERO
## Seconds of work done on the job.
var progress := 0.0
## Why the last BuildOrder was refused ("" = it wasn't): "scrap" or a site problem.
var last_error := ""


func _state_scripts() -> Dictionary:
	return CONSTRUCTOR_STATES


func _initial_state() -> StringName:
	return &"standby"


func after_move_state() -> StringName:
	return &"standby"


func guard_state() -> StringName:
	return &"standby"


## Takes a job. Returns false (see last_error) when the site is bad or the
## team can't pay; the current job is then kept.
func order_build(item: BuildableData, at: Vector2) -> bool:
	last_error = Builder.site_problem(unit, item, at, [unit.get_rid()])
	if last_error != "":
		return false
	var economy := Economy.of(unit.get_tree())
	cancel_job()
	if economy == null or not economy.spend(unit.team, item.cost):
		last_error = "scrap"
		return false
	_clear_order_state()
	job = item
	site = at
	progress = 0.0
	home = at
	machine.transition_to(&"construct")
	return true


## Drops the current job, refunding it.
func cancel_job() -> void:
	if job:
		var economy := Economy.of(unit.get_tree())
		if economy:
			economy.deposit(unit.team, job.cost)
	job = null
	progress = 0.0


## 0..1 progress of the current job.
func job_ratio() -> float:
	return clampf(progress / job.build_time, 0.0, 1.0) if job and job.build_time > 0.0 else 0.0


## Called by the construct state when the work is done.
func finish_job() -> void:
	var item := job
	job = null
	progress = 0.0
	var structure := UnitFactory.spawn(item.scene, unit.team, site, SpawnLayers.units(unit.get_tree()),
		UnitFactory.ControllerKind.AI, item.ai_profile)
	structure_built.emit(structure)
	if unit.team == Visibility.player_team(unit.get_tree()):
		EventBus.alert_raised.emit("%s ready" % item.display_name, site, false)
	home = unit.global_position
	machine.transition_to(&"standby")


func order_move(destination: Vector2, mode := MoveMode.Id.RUSH) -> void:
	cancel_job()
	super(destination, mode)


func order_hold() -> void:
	cancel_job()
	super()


func order_follow(new_leader: Node2D, offset: Vector2) -> void:
	cancel_job()
	super(new_leader, offset)


func order_attack(_enemy: Node2D) -> void:
	pass  # unarmed


func order_label() -> String:
	return "build" if job else super()


func _perceive() -> void:
	pass  # unarmed: no targets
