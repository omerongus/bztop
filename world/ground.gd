@tool
class_name Ground
extends Node2D
## The ground plane of a map: the area units play on. The view draws it.

## Emitted when `area` changes (the view redraws).
signal changed

## Ground rectangle covered by the map.
@export var area := Rect2(-1500, -1000, 3000, 2000):
	set(value):
		area = value
		changed.emit()


func _ready() -> void:
	WorldView.attach(self, WorldView.KIND_GROUND)
