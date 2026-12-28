class_name SquadPanel
extends HitCanvas
## Selecting and following your units from anywhere, along the bottom edge:
## - a tile per kind of building (Foundry, Factory),
## - a card per squad (see Squads): number, place seen from your tank, units,
##   health and what it does. Click selects it, Shift adds; so does its F key,
## - over a selected card, a row per unit: click one, or drag over several;
##   double-click takes every unit of that type on the map,
## - a line with the keys: how to select, or the orders once you have units,
## - while the command map is open (see Minimap), the roll call: the rows of
##   every squad and building, down the left side.

const CARD := Vector2(124.0, 76.0)
const TILE := Vector2(48.0, 36.0)
const GAP := 5.0
## Height (px) of a unit's row, and of a squad's strip with its gap.
const ROW := 16.0
const STRIP := 15.0
const STRIP_STEP := 18.0
## Gap (px) between two squads in the roll call.
const SQUAD_GAP := 3.0
## Room (px) between a panel's edge and its content.
const PAD := 8.0
const ROLL_WIDTH := 212.0
## Rows over a card before the rest is only counted.
const MOST_ROWS := 10
## Height (px) of the line with the keys.
const HINT := 17.0
## Height (px) the panel takes at the bottom with its cards.
const HEIGHT := CARD.y + HINT
## Seconds between two drawings: it reads every unit.
const REDRAW := 0.1

## Free space of the HUD for the cards, from Hud's layout (left, right).
var _left := 0.0
var _right := 640.0
var _wait := 0.0
## Whether the left button was pressed on a row and is still held.
var _dragging := false
## The rows drawn last: [Rect2, Unit].
var _rows: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Where the cards may go (px, in the HUD).
func set_room(left: float, right: float) -> void:
	_left = left
	_right = right


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = REDRAW
		queue_redraw()


# --- What it shows ----------------------------------------------------------

## What `unit` is doing, in one word ("" when unknown: an online guest's copy).
static func state_of(unit: Unit) -> String:
	if unit is MobileBuilding:
		return MobileBuilding.Mode.keys()[(unit as MobileBuilding).mode]
	var ai := unit.controller as UnitAIController
	if ai == null:
		return ""
	if ai.state_id() in [&"attack", &"chase"]:
		return "FIGHT"
	if ai is ConstructorController and (ai as ConstructorController).job != null:
		return "BUILD"
	if ai is HarvesterController:
		return "WORK"
	var order := ai.order_label()
	if order == "":
		return "IDLE"
	return "MOVE" if ai.move_active else order.to_upper()


## What a squad does: a fight counts for all, else what most of them do.
static func state_of_all(states: Array) -> String:
	if states.has("FIGHT"):
		return "FIGHT"
	var best := ""
	for state: String in states:
		if best == "" or states.count(state) > states.count(best):
			best = state
	return best


static func state_color(state: String) -> Color:
	match state:
		"FIGHT":
			return HudTheme.WARNING
		"IDLE", "PACKED":
			return HudTheme.ACCENT  # waits for you
	return HudTheme.DIM_COLOR


## Direction and distance of `to` from `from`: "NE 142 m".
static func bearing(from: Vector2, to: Vector2) -> String:
	const NAMES := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
	var offset := to - from
	return "%s %d m" % [NAMES[posmod(roundi(offset.angle() / (TAU / NAMES.size())), NAMES.size())],
		roundi(offset.length() * WorldView.METRES_PER_PX)]


## How many cards fit `width` px when there are `count`; if not all do, there
## is room left for the tile that counts the others.
static func cards_that_fit(count: int, width: float) -> int:
	var fit := floori((width + GAP) / (CARD.x + GAP))
	if count <= fit:
		return count
	return maxi(floori((width - TILE.x) / (CARD.x + GAP)), 0)


## The first `count` squads; if none of them is selected but a later one is,
## that one takes the last card, so what you select always shows.
static func shown_squads(squads: Array, count: int, is_selected: Callable) -> Array:
	var shown := squads.slice(0, count)
	var rest := squads.slice(count).filter(is_selected)
	if count > 0 and not rest.is_empty() and not shown.any(is_selected):
		shown[-1] = rest[0]
	return shown


## [the first unit, how many] per type, by name.
static func by_type(units: Array) -> Array:
	var types := {}
	for unit: Unit in units:
		if types.has(unit.stats):
			types[unit.stats][1] += 1
		else:
			types[unit.stats] = [unit, 1]
	var kinds := types.values()
	kinds.sort_custom(func(a: Array, b: Array): return a[0].stats.display_name < b[0].stats.display_name)
	return kinds


## `units` by type, then always in the same order.
static func in_order(units: Array) -> Array:
	var keys: Array = units.map(func(u: Unit): return [u.stats.display_name, u.get_instance_id(), u])
	keys.sort()  # compares the name, then the id, which is unique
	return keys.map(func(key: Array): return key[2])


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	begin_hits()
	_rows.clear()
	var selection := SelectionManager.of(get_tree())
	if selection:
		var chosen := {}  # as a set: every unit asks whether it is in it
		for unit in selection.get_selected():
			chosen[unit] = true
		var squads := selection.squads()
		var bases := selection.commandable_units().filter(func(n): return n is MobileBuilding)
		var map := Minimap.is_open(get_tree())
		_draw_keys(chosen)
		_draw_cards(squads, bases, chosen, not map)
		if map:
			_draw_roll_call(squads, bases, chosen)
	end_hits()


func _draw_cards(squads: Array, bases: Array, chosen: Dictionary, unfold: bool) -> void:
	var kinds := by_type(bases)
	var tiles := ceili(kinds.size() / 2.0) * (TILE.x + GAP)
	var count := cards_that_fit(squads.size(), _right - _left - tiles)
	var hidden := squads.size() - count
	var shown := shown_squads(squads, count, func(s): return _share(s.units, chosen) > 0.0)
	var width := tiles + count * (CARD.x + GAP) - GAP + (TILE.x + GAP if hidden > 0 else 0.0)
	var x := Hud.centred_x(width, size.x, _left, _right)
	var top := size.y - Hud.MARGIN - HEIGHT
	for i in kinds.size():  # two over each other
		var at := Vector2(x + i / 2 * (TILE.x + GAP), top + (i % 2) * (TILE.y + CARD.y - 2.0 * TILE.y))
		var kind: Array = kinds[i]
		var same := bases.filter(func(b: Unit): return b.stats == kind[0].stats)
		_draw_tile(Rect2(at, TILE), kind[0], same, _share(same, chosen) > 0.0)
	x += tiles
	for i in count:
		var card := Rect2(Vector2(x, top), CARD)
		_draw_card(card, shown[i], chosen)
		if unfold and _share(shown[i].units, chosen) > 0.0:
			_draw_unfolded(card, shown[i], chosen)
		x += CARD.x + GAP
	if hidden > 0:
		var more := Rect2(Vector2(x, top), TILE)
		_draw_back(more)
		write(more.position + Vector2(PAD, 15), "+%d" % hidden, HudTheme.ACCENT)
		write(more.position + Vector2(PAD, 28), KeyBindings.label(&"command_map"), HudTheme.DIM_COLOR)


func _draw_back(rect: Rect2) -> void:
	draw_style_box(get_theme_stylebox("panel", "PanelContainer"), rect)


func _draw_tile(rect: Rect2, building: Unit, same: Array, chosen: bool) -> void:
	_draw_back(rect)
	if chosen or hovered(rect):
		draw_rect(rect.grow(-4), Color(HudTheme.ACCENT, 0.45 if chosen else 0.15))
	icon(building, rect.position + Vector2(PAD, 5))
	if same.size() > 1:
		write(rect.position + Vector2(PAD + 21, 17), str(same.size()))
	bar(Rect2(rect.position + Vector2(PAD, 25), Vector2(rect.size.x - 2.0 * PAD, 3)), building.health.ratio())
	if same.any(func(b: MobileBuilding): return b.mode == MobileBuilding.Mode.PACKED):
		draw_rect(rect.grow(-3), HudTheme.ACCENT, false, 1.0)  # waits to be deployed
	hit(rect, func(click: InputEvent): _select(same, click.shift_pressed))


func _draw_card(rect: Rect2, squad: Squads.Band, chosen: Dictionary) -> void:
	_draw_back(rect)
	var inside := rect.grow(-PAD)
	_draw_strip(Rect2(inside.position, Vector2(inside.size.x, STRIP)), squad, chosen, hovered(rect))
	var x := inside.position.x
	for kind: Array in by_type(squad.units):
		var number := str(kind[1]) if kind[1] > 1 else ""
		if x + 22.0 + text_width(number) > inside.end.x:
			break
		icon(kind[0], Vector2(x, inside.position.y + 20))
		x += 22.0
		if number:
			x += write(Vector2(x, inside.position.y + 32), number) + 7.0
	bar(Rect2(inside.position + Vector2(0, 39), Vector2(inside.size.x, 4)), squad.health())
	var state := state_of_all(squad.units.map(state_of))
	write(inside.position + Vector2(0, 57), state, state_color(state))
	write_right(Vector2(inside.end.x, inside.position.y + 57), "x%d" % squad.units.size(), HudTheme.DIM_COLOR)
	hit(rect, func(click: InputEvent): _select(squad.units, click.shift_pressed))


## Number and place of a squad; lit when all of it is selected. A dot marks a
## squad the player made.
func _draw_strip(rect: Rect2, squad: Squads.Band, chosen: Dictionary, over: bool) -> void:
	var share := _share(squad.units, chosen)
	var lit := share == 1.0
	draw_rect(rect, HudTheme.ACCENT if lit else Color(HudTheme.ACCENT, 0.3 if over or share > 0.0 else 0.12))
	var title := name_of(squad)
	var at := rect.position + Vector2(4, 12)
	draw_string(HudTheme.title_font(), at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, HudHeader.TITLE_SIZE,
		HudTheme.INK if lit else HudTheme.ACCENT)
	if squad.fixed:
		at.x += HudTheme.title_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, HudHeader.TITLE_SIZE).x
		draw_rect(Rect2(at + Vector2(1, -7), Vector2(4, 4)), HudTheme.INK if lit else HudTheme.ACCENT)
	var player := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Node2D
	if player:
		write_right(Vector2(rect.end.x - 4, rect.position.y + 12), bearing(player.global_position, squad.center()),
			HudTheme.INK if lit else HudTheme.TEXT_COLOR)


## "F3", or "#9" for a squad without a function key.
static func name_of(squad: Squads.Band) -> String:
	return ("F%d" if squad.number <= SelectionManager.GROUP_COUNT else "#%d") % squad.number


## The units of a selected squad, over its card.
func _draw_unfolded(card: Rect2, squad: Squads.Band, chosen: Dictionary) -> void:
	var units := in_order(squad.units)
	var rows := mini(units.size(), MOST_ROWS)
	var height := rows * ROW + 2.0 * PAD
	var rect := Rect2(card.position - Vector2(0, height - 3.0), Vector2(card.size.x, height))
	_draw_back(rect)
	for i in rows:
		var line := Rect2(rect.position + Vector2(PAD, PAD + i * ROW), Vector2(rect.size.x - 2.0 * PAD, ROW))
		if i == rows - 1 and units.size() > rows:
			write(line.position + Vector2(6, 12), "+%d more" % (units.size() - rows + 1), HudTheme.DIM_COLOR)
		else:
			_draw_row(line, units[i], chosen, false)


func _draw_roll_call(squads: Array, bases: Array, chosen: Dictionary) -> void:
	var top := Hud.TOP_BAR_HEIGHT + Hud.MARGIN
	# Down to the tank panel, which is about as tall as the cards.
	var room := size.y - top - HEIGHT - 3.0 * Hud.MARGIN - 2.0 * PAD
	var bases_height := STRIP_STEP + bases.size() * ROW if not bases.is_empty() else 0.0
	var all := func(_s): return true
	var selected := func(s): return _share(s.units, chosen) > 0.0
	var none := func(_s): return false
	var open := all
	for choice: Callable in [all, selected, none]:  # a big army: fewer rows
		open = choice
		if roll_height(squads, open) + bases_height <= room:
			break
	var rect := Rect2(Hud.MARGIN, top, ROLL_WIDTH, roll_height(squads, open) + bases_height + 2.0 * PAD)
	_draw_back(rect)
	var line := Rect2(rect.position + Vector2(PAD, PAD), Vector2(ROLL_WIDTH - 2.0 * PAD, ROW))
	for squad: Squads.Band in squads:
		var strip := Rect2(line.position, Vector2(line.size.x, STRIP))
		_draw_strip(strip, squad, chosen, hovered(strip))
		hit(strip, func(click: InputEvent): _select(squad.units, click.shift_pressed))
		line.position.y += STRIP_STEP
		if open.call(squad):
			for unit: Unit in in_order(squad.units):
				_draw_row(line, unit, chosen, true)
				line.position.y += ROW
		line.position.y += SQUAD_GAP
	if not bases.is_empty():
		write(line.position + Vector2(4, 12), "BASE", HudTheme.DIM_COLOR)
		line.position.y += STRIP_STEP
		for base: Unit in in_order(bases):
			_draw_row(line, base, chosen, true)
			line.position.y += ROW


## Height (px) of the squads in the roll call; `open(squad)`: its units show.
static func roll_height(squads: Array, open: Callable) -> float:
	var height := 0.0
	for squad: Squads.Band in squads:
		height += STRIP_STEP + SQUAD_GAP + (squad.units.size() * ROW if open.call(squad) else 0.0)
	return height


## One unit: icon, name (when `wide`), health and what it does.
func _draw_row(rect: Rect2, unit: Unit, chosen: Dictionary, wide: bool) -> void:
	var lit := chosen.has(unit)
	if lit or hovered(rect):
		draw_rect(rect, Color(HudTheme.ACCENT, 0.28 if lit else 0.12))
	if lit:
		draw_rect(Rect2(rect.position, Vector2(3, rect.size.y)), HudTheme.ACCENT)
	icon(unit, rect.position + Vector2(6, 0))
	var x := rect.position.x + 30.0
	if wide:
		write(Vector2(x, rect.position.y + 12), unit.stats.display_name.left(12))
		x += 86.0
	bar(Rect2(x, rect.position.y + 6, 22, 4), unit.health.ratio())
	var state := state_of(unit)
	write(Vector2(x + 27, rect.position.y + 12), state.left(8), state_color(state))
	_rows.append([rect, unit])
	hit(rect, _on_row.bind(unit))


## The keys that select; with units selected, the keys that give orders.
func _draw_keys(chosen: Dictionary) -> void:
	var title := "Select:"
	var keys := [["F1-F%d" % SelectionManager.GROUP_COUNT, "squad"], ["{select_near}", "near you"],
		["{command_mode}", "+ drag"], ["{command_map}", "map (hold)"]]
	if not chosen.is_empty():
		title = "%d selected" % chosen.size()
		var input := CommandInput.of(get_tree())
		var building := chosen.keys().any(func(n): return n is MobileBuilding)
		keys = [["{order_here}", "order"], ["{move_mode_toggle}", MoveMode.label(input.move_mode) if input else "mode"],
			["{order_follow}", "follow"], ["{order_hold}", "deploy" if building else "hold"], ["{order_return}", "home"]]
	const SPACE := 18.0
	const KEY_GAP := 5.0
	var width := text_width(title)
	for pair: Array in keys:
		pair[0] = KeyBindings.fill(pair[0])
		width += SPACE + text_width(pair[0]) + KEY_GAP + text_width(pair[1])
	var x := Hud.centred_x(width, size.x, _left + 10.0, _right - 10.0)
	var y := size.y - Hud.MARGIN
	draw_rect(Rect2(x - 10.0, y - 13.0, width + 20.0, HINT), Color(HudTheme.PANEL_COLOR, 0.75))
	x += write(Vector2(x, y), title)
	for pair: Array in keys:
		x += SPACE + write(Vector2(x + SPACE, y), pair[0], HudTheme.ACCENT) + KEY_GAP
		x += write(Vector2(x, y), pair[1])


# --- Selecting --------------------------------------------------------------

## Share (0..1) of `units` that is selected.
static func _share(units: Array, chosen: Dictionary) -> float:
	var count := 0
	for unit: Unit in units:
		count += int(chosen.has(unit))
	return count / float(maxi(units.size(), 1))


func _select(units: Array, additive: bool) -> void:
	SelectionManager.of(get_tree()).select_where(func(n): return units.has(n), additive)
	queue_redraw()


func _on_row(click: InputEventMouseButton, unit: Unit) -> void:
	if not is_instance_valid(unit):
		return
	_dragging = true
	if click.double_click:
		SelectionManager.of(get_tree()).select_where(func(n): return (n as Unit).stats == unit.stats, click.shift_pressed)
		queue_redraw()
	else:
		_select([unit], click.shift_pressed)


## Dragging over the rows adds them. (Here and not in the rows: the one that
## was pressed keeps the mouse.)
func _input(event: InputEvent) -> void:
	if not _dragging:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_dragging = false
	elif event is InputEventMouseMotion:
		var at: Vector2 = (make_input_local(event) as InputEventMouseMotion).position
		for row: Array in _rows:
			if row[0].has_point(at) and is_instance_valid(row[1]):
				_select([row[1]], true)
				return
