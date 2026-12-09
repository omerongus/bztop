class_name MineVisual
extends Node2D
## Top-down mine: its pixel art in team colours and a light that blinks once
## armed. Hidden unless the player's team sees it (Mine.seen_by).

## Seconds until the next visibility check.
var _check := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.2
		var mine := get_parent() as Mine
		visible = mine != null and mine.seen_by(Visibility.player_team(get_tree()))
		if mine and material == null:
			material = SpriteCatalog.team_material(mine.team)  # a mine never changes sides
	queue_redraw()


func _draw() -> void:
	var mine := get_parent() as Mine
	if mine == null:
		return
	SpriteCatalog.draw_frame(self, SpriteCatalog.sheet("mine", "hull", mine.team), 0.0)
	var lit := not mine.is_armed() or fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.3
	if lit:
		draw_circle(Vector2.ZERO, 2.2, Color(1.0, 0.35, 0.25) if mine.is_armed() else Color(1.0, 0.8, 0.3))
