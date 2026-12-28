class_name HitCanvas
extends Control
## A control that draws its own small parts (text, icons, bars) and takes
## clicks only on the spots it names while drawing: _draw() calls begin_hits(),
## hit() per spot, end_hits(). The rest lets shots and clicks through.

const FONT_SIZE := HudTheme.SMALL_FONT_SIZE

## Pool of invisible controls, one per spot, and how many are in use.
var _spots: Array[Control] = []
var _used := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func begin_hits() -> void:
	_used = 0


## A spot of the canvas that calls `clicked(event)` on a left press.
func hit(rect: Rect2, clicked: Callable) -> void:
	if _used == _spots.size():
		var spot := Control.new()
		spot.add_to_group(Hud.BLOCKING_GROUP)
		spot.gui_input.connect(_on_input.bind(spot))
		add_child(spot)
		_spots.append(spot)
	var spot := _spots[_used]
	spot.position = rect.position
	spot.size = rect.size
	spot.visible = true
	spot.set_meta(&"clicked", clicked)
	_used += 1


func end_hits() -> void:
	for i in range(_used, _spots.size()):
		_spots[i].visible = false


func _on_input(event: InputEvent, spot: Control) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		(spot.get_meta(&"clicked") as Callable).call(click)
		spot.accept_event()


func hovered(rect: Rect2) -> bool:
	return rect.has_point(get_local_mouse_position())


static func text_width(text: String) -> float:
	return HudTheme.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


## Writes at the baseline `at`; returns the width of the text.
func write(at: Vector2, text: String, color := HudTheme.TEXT_COLOR) -> float:
	draw_string(HudTheme.font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
	return text_width(text)


## Writes so that the text ends at `at`.
func write_right(at: Vector2, text: String, color := HudTheme.TEXT_COLOR) -> void:
	write(at - Vector2(text_width(text), 0), text, color)


func bar(rect: Rect2, ratio: float) -> void:
	var color := health_color(ratio)
	draw_rect(rect, Color(color, 0.16))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(ratio, 0.0, 1.0), rect.size.y)), color)


## The unit's icon at half size (20 x 15 px).
func icon(unit: Unit, at: Vector2) -> void:
	var texture := SpriteCatalog.unit_icon(SpriteCatalog.key_of(unit))
	if texture:
		draw_texture_rect(texture, Rect2(at.floor(), texture.get_size() * 0.5), false)


## The same limits as the player's own hull (TankPanel).
static func health_color(ratio: float) -> Color:
	if ratio < TankPanel.LOW_HULL:
		return HudTheme.WARNING
	return HudTheme.ACCENT if ratio < TankPanel.HULL_CAUTION else HudTheme.PHOSPHOR
