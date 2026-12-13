class_name TankPanel
extends PanelContainer
## Bottom-left panel for the player's own tank: hull, ammo, cargo and one slot
## per weapon saying plainly whether it fires now and, if not, why (reloading,
## no ammo, target out of range or too close; see weapon_state()). Hull and
## ammo blink as warnings when low. A respawn countdown while destroyed.

## Weapon slot levels (weapon_state()).
enum Level { READY, CAUTION, BLOCKED }

## Below this hull ratio the hull bar warns.
const LOW_HULL := 0.3
## Ammo for fewer than this many main-gun shots counts as low.
const LOW_AMMO_SHOTS := 3
## Width (px) of the bar titles, so all the bars line up in one column.
const BAR_TITLE_WIDTH := 84.0

## Unit name / status line.
var _title: Label
## Ground under the tank and its effects.
var _terrain: Label
var _hull := StatBar.new("HULL", HudTheme.PHOSPHOR)
var _ammo := StatBar.new("AMMO", HudTheme.ACCENT)
var _cargo := StatBar.new("CARGO", Color(0.75, 0.7, 0.55))
var _primary := StatBar.new("", HudTheme.PHOSPHOR)
var _secondary := StatBar.new("", HudTheme.PHOSPHOR)
## Mines laid / allowed and their cost (M).
var _mines: Label
## Damage drawing beside the name.
var _schematic := HullSchematic.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	add_child(column)
	column.add_child(HudHeader.new("VEHICLE STATUS"))
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	column.add_child(head)
	head.add_child(_schematic)
	var names := VBoxContainer.new()
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", 0)
	head.add_child(names)
	_title = HudTheme.label()
	names.add_child(_title)
	_terrain = HudTheme.label("", true, HudTheme.DIM_COLOR)
	names.add_child(_terrain)
	for bar in [_hull, _ammo, _cargo, _primary, _secondary]:
		column.add_child(bar)
		bar.title_width = BAR_TITLE_WIDTH
	_mines = HudTheme.label("", true, HudTheme.DIM_COLOR)
	column.add_child(_mines)


func _process(_delta: float) -> void:
	var unit := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	var alive := is_instance_valid(unit)
	for bar in [_hull, _ammo, _cargo, _primary, _secondary]:
		bar.visible = alive
	_terrain.visible = alive
	_mines.visible = alive
	_schematic.visible = alive
	if not alive:
		_title.text = "DESTROYED — respawn in %.1f s" % _respawn_time()
		_title.add_theme_color_override("font_color", HudTheme.WARNING)
		return
	_title.text = unit.stats.display_name.to_upper()
	if unit.stats.on_foot:
		_title.text += "  ·  ON FOOT · Space in"
	elif unit.cockpit:
		_title.text += "  ·  Space out"
	if unit.disguise_team >= 0:
		_title.text += "  ·  DISGUISED"
	_title.add_theme_color_override("font_color", HudTheme.TEXT_COLOR)
	_terrain.text = "%s: %s" % [unit.terrain.display_name, unit.terrain.describe()] if unit.terrain else "Open ground"
	var field := Terrain.heights(get_tree())
	if field and not field.is_flat():
		_terrain.text += "  ·  alt %+d m" % roundi(field.height_at(unit.global_position) * 0.1)
	_terrain.add_theme_color_override("font_color", HudTheme.WARNING if unit.terrain and unit.terrain.speed_multiplier < 1.0 else HudTheme.DIM_COLOR)
	var blink := fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.5
	var low_hull := unit.health.ratio() < LOW_HULL
	_set_title(_hull, "HULL LOW" if low_hull and blink else "HULL")
	_hull.fill_color = HudTheme.WARNING if low_hull else HudTheme.PHOSPHOR
	_hull.set_values(unit.health.current, unit.health.max_health)
	_schematic.show_hull(unit.health.ratio(), unit.stats.on_foot)
	_ammo.visible = unit.ammo != null
	if unit.ammo:
		var shot_cost := unit.primary.data.ammo_cost if unit.primary and unit.primary.data else 0.0
		var low_ammo := shot_cost > 0.0 and unit.ammo.current < shot_cost * LOW_AMMO_SHOTS
		_set_title(_ammo, "AMMO LOW" if low_ammo and blink else "AMMO")
		_ammo.fill_color = HudTheme.WARNING if low_ammo else HudTheme.ACCENT
		_ammo.set_values(unit.ammo.current, unit.ammo.max_ammo,
			"RTB · %d" % ceili(unit.ammo.current) if low_ammo else "")
	_cargo.visible = unit.cargo != null
	if unit.cargo:
		_cargo.set_values(unit.cargo.amount, unit.cargo.capacity,
			"FULL" if unit.cargo.is_full() else "")
	var aim: Vector2 = unit.controller.aim_point if unit.controller else Vector2.INF
	_show_weapon(_primary, unit.primary, unit.ammo, aim, "LMB")
	_show_weapon(_secondary, unit.secondary, unit.ammo, aim, "RMB")
	_mines.visible = not unit.stats.on_foot
	_mines.text = "M MINES %d/%d · %d each" % [Mine.count(get_tree(), unit.team), Mine.MAX_PER_TEAM, Mine.COST]


func _show_weapon(bar: StatBar, weapon: WeaponComponent, ammo: AmmoComponent, aim: Vector2, button: String) -> void:
	bar.visible = weapon != null and weapon.data != null
	if not bar.visible:
		return
	_set_title(bar, "%s  %s" % [button, weapon.data.display_name.to_upper()])
	var state := weapon_state(weapon, ammo, aim)
	bar.fill_color = [HudTheme.PHOSPHOR, HudTheme.ACCENT, HudTheme.WARNING][state.level]
	var interval := weapon.data.fire_interval
	bar.set_values(interval - weapon.cooldown, interval, state.text)


## Whether `weapon` fires now and why not: {text, level (Level)}. Out of range
## or too close still fires (the shot falls short or long), so it's a caution.
static func weapon_state(weapon: WeaponComponent, ammo: AmmoComponent, aim: Vector2) -> Dictionary:
	var data := weapon.data
	if ammo != null and ammo.current < data.ammo_cost:
		return {text = "NO AMMO", level = Level.BLOCKED}
	if weapon.cooldown > 0.0:
		return {text = "RELOAD %.1f s" % weapon.cooldown, level = Level.BLOCKED}
	if aim != Vector2.INF:
		var distance := weapon.global_position.distance_to(aim)
		if distance > data.projectile_range * weapon.range_multiplier:
			return {text = "OUT OF RANGE", level = Level.CAUTION}
		if data.lobbed and distance < data.min_range:
			return {text = "TOO CLOSE", level = Level.CAUTION}
	return {text = "READY", level = Level.READY}


func _set_title(bar: StatBar, title: String) -> void:
	if bar.title != title:
		bar.title = title
		bar.queue_redraw()


func _respawn_time() -> float:
	var sync := NetSync.of(get_tree())
	if sync and NetSession.is_guest(get_tree()):
		return sync.respawn_time
	var respawner := get_tree().get_first_node_in_group(Respawner.PLAYER_GROUP) as Respawner
	return respawner.time_left() if respawner else 0.0
