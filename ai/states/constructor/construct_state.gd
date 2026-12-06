extends AIState
## Constructor at work: drive next to the site, wait until nobody stands on
## it (allied AI units are asked to move), then build.

## Extra distance (px) beyond both footprints at which the work starts.
const WORK_DISTANCE := 30.0


func physics_update(delta: float) -> void:
	var c := ai as ConstructorController
	if c.job == null:
		machine.transition_to(&"standby")
		return
	var unit := ai.unit
	ai.aim_point = c.site  # the crane points at the work
	var reach: float = c.job.footprint_radius + unit.stats.radius + WORK_DISTANCE
	if unit.global_position.distance_to(c.site) > reach:
		ai.move_dir = (ai.navigate_to(c.site) + ai.separation() * 0.5).limit_length(1.0)
		return
	if c.progress <= 0.0 and _site_occupied(c):
		return  # wait for the site to clear
	c.progress += delta
	if c.progress >= c.job.build_time:
		c.finish_job()


## True while a unit (other than the constructor) stands on the site; allied
## AI units there are told to move off it.
func _site_occupied(c: ConstructorController) -> bool:
	var occupied := false
	for node in ai.unit.get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var other := node as Unit
		if other == null or other == ai.unit:
			continue
		var offset := other.global_position - c.site
		var clearance: float = c.job.footprint_radius + other.stats.radius
		if offset.length() > clearance:
			continue
		occupied = true
		var other_ai := other.controller as UnitAIController
		if other.team == ai.unit.team and other_ai and other_ai.accepts_orders() and other_ai.state_id() != &"move":
			var away := offset.normalized() if offset.length() > 1.0 else Vector2.RIGHT
			other_ai.give_order(MoveOrder.new(c.site + away * (clearance + 40.0)))
	return occupied
