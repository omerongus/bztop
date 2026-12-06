extends Node2D
## Placeholder cargo hopper for Harvesters: a box that fills up with scrap.

## Hopper size in px.
const SIZE := Vector2(18, 18)

## Cargo of the parent unit.
var cargo: CargoComponent


func _ready() -> void:
	cargo = CargoComponent.of(get_parent())
	if cargo:
		cargo.changed.connect(func(_a, _c): queue_redraw())


func _draw() -> void:
	var r := Rect2(-SIZE * 0.5, SIZE)
	draw_rect(r, Color(0, 0, 0, 0.5))
	if cargo:
		var fill := SIZE.y * cargo.ratio()
		draw_rect(Rect2(Vector2(r.position.x, r.end.y - fill), Vector2(SIZE.x, fill)), Color(0.75, 0.7, 0.55))
	draw_rect(r, Color(0.8, 0.8, 0.8), false, 1.5)
