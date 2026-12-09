@tool
class_name HeightFeature
extends Node2D
## One landform of a map's height field (see Heightfield): a hill, a ridge, a
## flat-topped mesa, a crater or a ramp. Steep ones are walls (Heightfield.CLIFF_SLOPE). Heights are in ground px, like distances.
## Pure data: the field samples height_at_local(), the views draw the result.

enum Form { HILL, RIDGE, MESA, CRATER, RAMP }

## Group of every HeightFeature.
const GROUP := "height_features"

## Kind of landform.
@export var form := Form.HILL
## Radius (px) of its footprint; for a ridge, half its width.
@export var radius := 250.0
## Peak height in px (for a crater, the depth of its bowl).
@export var height := 80.0
## RIDGE: the far end of its spine. RAMP: its low end. Relative to the node.
@export var to := Vector2.ZERO
## MESA only: share of the radius taken by the slope (small = cliff).
@export_range(0.05, 1.0, 0.05) var flank := 0.35


## Before any _ready, so an early Ground.heights() already sees every feature.
func _enter_tree() -> void:
	add_to_group(GROUP)


## Footprint relative to the node.
func local_bounds() -> Rect2:
	var spine := Rect2(Vector2.ZERO, Vector2.ZERO)
	if form == Form.RIDGE or form == Form.RAMP:
		spine = spine.expand(to)
	return spine.grow(radius * (1.3 if form == Form.CRATER else 1.0))


## Height this feature gives at `point` (relative to the node).
func height_at_local(point: Vector2) -> float:
	var distance := point.length()
	if form == Form.RIDGE:
		distance = point.distance_to(Geometry2D.get_closest_point_to_segment(point, Vector2.ZERO, to))
	if form == Form.RAMP:  # falls evenly from `height` at the node to 0 at `to`
		var along := clampf(point.dot(to) / maxf(to.length_squared(), 1.0), 0.0, 1.0)
		var aside := point.distance_to(to * along) / maxf(radius, 1.0)
		return height * (1.0 - along) * (1.0 - smoothstep(0.7, 1.0, aside))
	var u := distance / maxf(radius, 1.0)
	match form:
		Form.MESA:
			return height * (1.0 - smoothstep(1.0 - flank, 1.0, u))
		Form.CRATER:
			var bowl := -height * maxf(1.0 - pow(u / 0.8, 2.0), 0.0)
			var rim := height * 0.4 * maxf(1.0 - pow((u - 0.95) / 0.3, 2.0), 0.0)
			return bowl + rim
	return height * smoothstep(0.0, 1.0, 1.0 - u)
