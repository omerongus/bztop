class_name ArtilleryController
extends UnitAIController
## Artillery AI: shells enemies its TEAM can see (any ally, the Foundry or a
## scout may spot them through the fog of war), not only what it sees itself.
## Lobbed shells fly over walls, so there is no line-of-fire check, but the
## gun can't hit closer than its minimum range: it backs off instead.
## Short own sight: it needs spotters. Uses the combat states with its own
## stand-still "attack" state.

const ARTILLERY_STATES := {
	&"idle": preload("res://ai/states/idle_state.gd"),
	&"chase": preload("res://ai/states/chase_state.gd"),
	&"attack": preload("res://ai/states/artillery/bombard_state.gd"),
	&"retreat": preload("res://ai/states/retreat_state.gd"),
	&"move": preload("res://ai/states/move_state.gd"),
}


func _state_scripts() -> Dictionary:
	return ARTILLERY_STATES


## Spotted by the team (within the gun's reach) or seen by the crew.
func can_see(other: Node2D) -> bool:
	var reach := profile.sight_range * Terrain.sight_multiplier(unit.terrain)
	if unit.global_position.distance_to(other.global_position) <= reach \
			and Visibility.team_sees(unit.get_tree(), unit.team, other.global_position):
		return true
	return super(other)


## Closest the gun can hit, px.
func min_range() -> float:
	return unit.primary.data.min_range if unit.primary and unit.primary.data else 0.0


func fire_if_aimed() -> void:
	if distance_to_target() < min_range():
		return  # too close for the gun
	super()


## Lobbed shells fly over walls and friends.
func _line_of_fire_clear() -> bool:
	return true
