class_name FogVisual
extends Node2D
## Top-down fog of war (owned by TopDownView): darkens the ground the player's
## team can't see now, and more so where it has never looked.

var _fog := FogTexture.new()


func _ready() -> void:
	z_index = 3  # over units, shots and effects; under the command overlay
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # soft edges
	_connect.call_deferred()


func _connect() -> void:
	var visibility := Visibility.of(get_tree())
	if visibility:
		visibility.updated.connect(_refresh)


func _refresh(team: Team.Id) -> void:
	if team != Visibility.player_team(get_tree()):
		return
	visible = GameRules.fog_of_war()
	if visible:
		_fog.update(Visibility.of(get_tree()).grid(Visibility.player_team(get_tree())))
		queue_redraw()


func _draw() -> void:
	var visibility := Visibility.of(get_tree())
	if _fog.texture and visibility:
		draw_texture_rect(_fog.texture, FogTexture.area_of(visibility.grid(Visibility.player_team(get_tree()))), false)
