class_name TankPanel
extends PanelContainer
## Bottom-left panel for the player's own tank: hull, ammo, cargo and weapon
## reloads; a respawn countdown while destroyed.

## Unit name / status line.
var _title: Label
## Ground under the tank and its effects.
var _terrain: Label
var _hull := StatBar.new("HULL", Color(0.4, 0.9, 0.5))
var _ammo := StatBar.new("AMMO", Color(0.95, 0.8, 0.35))
var _cargo := StatBar.new("CARGO", Color(0.75, 0.7, 0.55))
var _primary := StatBar.new("", Color(0.55, 0.8, 1.0))
var _secondary := StatBar.new("", Color(0.55, 0.8, 1.0))


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	add_child(column)
	_title = HudTheme.label()
	column.add_child(_title)
	_terrain = HudTheme.label("", true, HudTheme.DIM_COLOR)
	column.add_child(_terrain)
	for bar in [_hull, _ammo, _cargo, _primary, _secondary]:
		column.add_child(bar)


func _process(_delta: float) -> void:
	var unit := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	var alive := is_instance_valid(unit)
	for bar in [_hull, _ammo, _cargo, _primary, _secondary]:
		bar.visible = alive
	_terrain.visible = alive
	if not alive:
		_title.text = "DESTROYED — respawn in %.1f s" % _respawn_time()
		_title.add_theme_color_override("font_color", HudTheme.WARNING)
		return
	_title.text = unit.stats.display_name.to_upper()
	if unit.stats.on_foot:
		_title.text += "  ·  ON FOOT  ·  Space: get in"
	elif unit.cockpit:
		_title.text += "  ·  Space: get out"
	if unit.disguise_team >= 0:
		_title.text += "  ·  DISGUISED (until you attack)"
	_title.add_theme_color_override("font_color", HudTheme.TEXT_COLOR)
	_terrain.text = "%s: %s" % [unit.terrain.display_name, unit.terrain.describe()] if unit.terrain else "Open ground"
	_terrain.add_theme_color_override("font_color", HudTheme.WARNING if unit.terrain and unit.terrain.speed_multiplier < 1.0 else HudTheme.DIM_COLOR)
	_hull.set_values(unit.health.current, unit.health.max_health)
	_ammo.visible = unit.ammo != null
	if unit.ammo:
		_ammo.set_values(unit.ammo.current, unit.ammo.max_ammo)
	_cargo.visible = unit.cargo != null
	if unit.cargo:
		_cargo.set_values(unit.cargo.amount, unit.cargo.capacity,
			"FULL" if unit.cargo.is_full() else "")
	_show_weapon(_primary, unit.primary, "LMB")
	_show_weapon(_secondary, unit.secondary, "RMB")


func _show_weapon(bar: StatBar, weapon: WeaponComponent, button: String) -> void:
	bar.visible = weapon != null and weapon.data != null
	if not bar.visible:
		return
	var title := "%s  %s" % [button, weapon.data.display_name.to_upper()]
	if bar.title != title:
		bar.title = title
		bar.queue_redraw()
	var interval := weapon.data.fire_interval
	bar.set_values(interval - weapon.cooldown, interval, "ready" if weapon.cooldown <= 0.0 else "%.1f s" % weapon.cooldown)


func _respawn_time() -> float:
	var respawner := get_tree().get_first_node_in_group(Respawner.PLAYER_GROUP) as Respawner
	return respawner.time_left() if respawner else 0.0
