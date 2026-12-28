class_name UpgradePanel
extends CanvasLayer
## The run upgrade pick (ENDLESS): while a pick is owed, the three upgrades on
## offer (four on an offer earned past the quota) sit under the top bar, styled
## like the HUD. Click one, or press Alt and its number. The game does not
## pause. An online guest sees the host's offer and sends its pick to the host
## (NetSync.send_pick). Co-op players pick in turns (RunState.take_turns): the
## cards are greyed out while it is the partner's turn.

## Keys that pick the upgrade at the same index of the offer.
const PICK_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4]
## Group of the visible card panel: alerts (AlertFeed) stay below it.
const GROUP := "upgrade_panel"
## Width (px, unscaled) of each upgrade card.
const CARD_WIDTH := 140.0

## Root Control, scaled like the HUD; holds the panel.
var _root: Control
## The panel with the header and the cards; hidden without an offer.
var _panel: PanelContainer
## The row of upgrade cards.
var _row: HBoxContainer
var _header := HudHeader.new("")
## Whether the cards take a pick from this player now (null = not set yet).
var _open: Variant = null
## The offer the cards show now (rebuilt whenever the offer changes).
var _shown: Array[String] = []
## Online guest: how many upgrades the run had when it sent its pick (-1 =
## none sent). The offer stays hidden until the host's run has one more, so a
## second press can't pick twice.
var _picked_at := -1


## Builds the panel, hidden until a pick is owed.
func _ready() -> void:
	layer = 11
	_root = Control.new()
	_root.name = "Root"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = HudTheme.get_theme()
	add_child(_root)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel",
		HudTheme._box(HudTheme.PANEL_COLOR, HudTheme.ACCENT, 3.0))
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_top = Hud.TOP_BAR_HEIGHT + Hud.MARGIN
	_panel.offset_bottom = _panel.offset_top
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	_root.add_child(_panel)
	_panel.add_to_group(GROUP)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(column)
	column.add_child(_header)
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_row)
	_panel.visible = false
	_apply_scale()


## Keeps the panel in step with the offer and the UI scale.
func _process(_delta: float) -> void:
	_apply_scale()
	var offer := _current_offer()
	if offer != _shown:
		_shown.assign(offer)
		_rebuild()
		_open = null
	if _open != _may_pick():
		_open = _may_pick()
		_header.title = "UPGRADE · PICK ONE" if _open else "UPGRADE · PARTNER PICKS"
		for card: Button in _row.get_children():
			card.disabled = not _open


func _may_pick() -> bool:
	var run := RunState.current
	return run != null and run.may_pick(NetSession.is_guest(get_tree()))


## The offer the player can pick from now: none outside a run. An online guest
## sees the host's offer (see NetSync.receive_run).
func _current_offer() -> Array[String]:
	var run := RunState.current
	if run == null or run.upgrades.size() == _picked_at:
		return []
	return run.offer


## Replaces the cards with one per upgrade of `_shown`.
func _rebuild() -> void:
	for card in _row.get_children():
		_row.remove_child(card)
		card.queue_free()
	_panel.visible = not _shown.is_empty()
	for i in _shown.size():
		var upgrade := load(_shown[i]) as RunUpgrade
		var card := HudTheme.button("Alt+%d  %s\n%s" % [i + 1, upgrade.display_name,
			upgrade.description])
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.custom_minimum_size.x = CARD_WIDTH
		card.add_theme_font_size_override("font_size", HudTheme.SMALL_FONT_SIZE)
		if upgrade.is_trade_off():
			card.add_theme_color_override("font_color", HudTheme.ACCENT)
		card.pressed.connect(_pick.bind(i))
		_row.add_child(card)


## Alt+1..4 picks the matching card.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not key.alt_pressed:
		return
	var index := PICK_KEYS.find(key.keycode)
	if index < 0 or index >= _shown.size():
		return
	get_viewport().set_input_as_handled()
	_pick(index)


## Fits the upgrade at `index` of the offer and tells the player. The alert
## points at their tank when they have one. An online guest sends the pick to
## the host instead (NetSync.send_pick).
func _pick(index: int) -> void:
	if not _may_pick():
		return
	if NetSession.is_guest(get_tree()):
		var sync := NetSync.of(get_tree())
		if sync and index >= 0 and index < _shown.size():
			sync.send_pick(_shown[index])
			_picked_at = RunState.current.upgrades.size() if RunState.current else -1
		return
	var run := RunState.current
	if run == null:
		return
	var upgrade := run.pick(index)
	if upgrade == null:
		return
	var tank := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	var at := tank.global_position if tank else Vector2.INF
	NetSync.alert_team(get_tree(), "%s fitted." % upgrade.display_name, at, false)


## Scales the panel with the HUD (Hud.ui_scale), as Hud._apply_scale does.
func _apply_scale() -> void:
	var factor := Hud.ui_scale()
	var screen := get_viewport().get_visible_rect().size
	if _root.scale.x == factor and _root.size.is_equal_approx(screen / factor):
		return
	_root.scale = Vector2(factor, factor)
	_root.position = Vector2.ZERO
	_root.size = screen / factor
