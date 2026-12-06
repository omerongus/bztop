@tool
class_name HoverMotor
extends Node
## Hovertank movement model. Pure function of (velocity, intent) so it can be
## unit-tested without physics. The owning Unit applies the result with
## move_and_slide().

## Movement tuning (set by the Unit from its UnitStats).
var stats: UnitStats
## Top speed multiplier from the ground under the unit (see TerrainType).
var speed_multiplier := 1.0


## Returns the new velocity after one step.
## - With input: velocity moves toward `move_dir * top_speed` at `acceleration`,
##   so direction changes carry momentum (the hover "slide").
## - Without input: velocity decays exponentially (glide).
func step(velocity: Vector2, move_dir: Vector2, boost: bool, delta: float) -> Vector2:
	if stats == null:
		return velocity
	var dir := move_dir.limit_length(1.0)
	if dir == Vector2.ZERO:
		return velocity * exp(-stats.glide_drag * delta)
	var top_speed := stats.max_speed * speed_multiplier * (stats.boost_multiplier if boost else 1.0)
	return velocity.move_toward(dir * top_speed, stats.acceleration * delta)
